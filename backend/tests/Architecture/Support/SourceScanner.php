<?php

namespace Tests\Architecture\Support;

use PhpToken;
use RecursiveDirectoryIterator;
use RecursiveIteratorIterator;
use SplFileInfo;

/**
 * Token-based static scanner used by the architecture guard tests (docs/TESTING_STRATEGY.md §3).
 *
 * It uses PHP's own tokenizer instead of regular expressions, so comments and string
 * literals never produce false positives. For each file it extracts:
 *  - class references: `use` imports (including grouped and aliased imports),
 *    trait uses, and fully-qualified names written inline;
 *  - reads of the current time: global now()/today()/date()/time()/microtime()/hrtime(),
 *    Carbon/Date static now()/today()/tomorrow()/yesterday(), and
 *    `new DateTime[Immutable]()` with no argument or with 'now'.
 */
final class SourceScanner
{
    private const TIME_FUNCTIONS = ['now', 'today', 'date', 'time', 'microtime', 'hrtime'];

    private const TIME_STATIC_METHODS = ['now', 'today', 'tomorrow', 'yesterday'];

    private const CLOCK_CLASSES = [
        'Carbon\\Carbon',
        'Carbon\\CarbonImmutable',
        'Illuminate\\Support\\Carbon',
        'Illuminate\\Support\\Facades\\Date',
    ];

    private const DATETIME_CLASSES = ['DateTime', 'DateTimeImmutable'];

    /**
     * PHP files under a directory, sorted. Missing directories yield an empty list.
     *
     * @return list<string>
     */
    public static function phpFilesIn(string $directory): array
    {
        if (! is_dir($directory)) {
            return [];
        }

        $files = [];
        $iterator = new RecursiveIteratorIterator(new RecursiveDirectoryIterator($directory, RecursiveDirectoryIterator::SKIP_DOTS));

        /** @var SplFileInfo $file */
        foreach ($iterator as $file) {
            if ($file->isFile() && $file->getExtension() === 'php') {
                $files[] = $file->getPathname();
            }
        }

        sort($files);

        return $files;
    }

    /**
     * Fully-qualified class/namespace names referenced by the file, with the line of first use.
     *
     * @return array<string, int> name => line
     */
    public static function classReferences(string $file): array
    {
        $tokens = self::significantTokens($file);
        $imports = self::imports($tokens);
        $references = [];

        foreach ($imports as $name => $line) {
            $references[$name] ??= $line;
        }

        foreach ($tokens as $token) {
            if ($token->is(T_NAME_FULLY_QUALIFIED)) {
                $references[ltrim($token->text, '\\')] ??= $token->line;
            }
        }

        return $references;
    }

    /**
     * Places where the file reads the current time.
     *
     * @return list<string> human-readable findings: "line N: description"
     */
    public static function currentTimeReads(string $file): array
    {
        $tokens = self::significantTokens($file);
        $aliases = self::importAliases($tokens);
        $findings = [];
        $count = count($tokens);

        for ($i = 0; $i < $count; $i++) {
            $token = $tokens[$i];
            $next = $tokens[$i + 1] ?? null;
            $previous = $tokens[$i - 1] ?? null;

            // Global function call: now(), \today(), date(...), ...
            if (($token->is(T_STRING) || $token->is(T_NAME_FULLY_QUALIFIED))
                && $next?->text === '('
                && in_array(strtolower(ltrim($token->text, '\\')), self::TIME_FUNCTIONS, true)
                && ! ($previous !== null && $previous->is([T_OBJECT_OPERATOR, T_NULLSAFE_OBJECT_OPERATOR, T_DOUBLE_COLON, T_FUNCTION, T_NEW, T_CONST]))
            ) {
                $findings[] = sprintf('line %d: %s()', $token->line, ltrim($token->text, '\\'));
            }

            // Static clock call: Carbon::now(), \Illuminate\Support\Facades\Date::today(), ...
            if ($token->is([T_STRING, T_NAME_QUALIFIED, T_NAME_FULLY_QUALIFIED])
                && $next?->is(T_DOUBLE_COLON)
                && isset($tokens[$i + 2])
                && in_array(strtolower($tokens[$i + 2]->text), self::TIME_STATIC_METHODS, true)
                && in_array(self::resolve($token->text, $aliases), self::CLOCK_CLASSES, true)
            ) {
                $findings[] = sprintf('line %d: %s::%s()', $token->line, $token->text, $tokens[$i + 2]->text);
            }

            // new DateTime() / new DateTimeImmutable('now')
            if ($token->is(T_NEW)
                && $next !== null
                && in_array(self::resolve($next->text, $aliases), self::DATETIME_CLASSES, true)
                && ($tokens[$i + 2] ?? null)?->text === '('
            ) {
                $argument = $tokens[$i + 3] ?? null;
                $readsNow = $argument?->text === ')'
                    || ($argument !== null && $argument->is(T_CONSTANT_ENCAPSED_STRING) && strtolower(trim($argument->text, '\'"')) === 'now');

                if ($readsNow) {
                    $findings[] = sprintf('line %d: new %s()', $token->line, ltrim($next->text, '\\'));
                }
            }
        }

        return $findings;
    }

    /**
     * @return list<PhpToken>
     */
    private static function significantTokens(string $file): array
    {
        $source = (string) file_get_contents($file);

        return array_values(array_filter(
            PhpToken::tokenize($source),
            static fn (PhpToken $token): bool => ! $token->isIgnorable(),
        ));
    }

    /**
     * Imported and trait-used names (fully qualified) with their line.
     *
     * @param  list<PhpToken>  $tokens
     * @return array<string, int>
     */
    private static function imports(array $tokens): array
    {
        $names = [];

        foreach (self::useStatements($tokens) as [$fullName, , $line]) {
            $names[$fullName] ??= $line;
        }

        return $names;
    }

    /**
     * @param  list<PhpToken>  $tokens
     * @return array<string, string> alias => fully qualified name
     */
    private static function importAliases(array $tokens): array
    {
        $aliases = [];

        foreach (self::useStatements($tokens) as [$fullName, $alias]) {
            $aliases[$alias] = $fullName;
        }

        return $aliases;
    }

    /**
     * Parses every `use` statement except closure `use (...)` clauses.
     * Handles `use A\B;`, `use A\B as C;`, `use A\{B, C as D};`, `use function ...;` and trait `use X, Y;`.
     *
     * @param  list<PhpToken>  $tokens
     * @return list<array{0: string, 1: string, 2: int}> [fully qualified name, alias, line]
     */
    private static function useStatements(array $tokens): array
    {
        $statements = [];
        $count = count($tokens);

        for ($i = 0; $i < $count; $i++) {
            if (! $tokens[$i]->is(T_USE) || ($tokens[$i - 1] ?? null)?->text === ')' || ($tokens[$i + 1] ?? null)?->text === '(') {
                continue;
            }

            $prefix = '';
            $current = '';
            $alias = null;
            $expectAlias = false;

            for ($j = $i + 1; $j < $count; $j++) {
                $token = $tokens[$j];

                if ($token->is([T_FUNCTION, T_CONST])) {
                    continue;
                }

                if ($token->is(T_AS)) {
                    $expectAlias = true;

                    continue;
                }

                if ($token->is([T_STRING, T_NAME_QUALIFIED, T_NAME_FULLY_QUALIFIED])) {
                    if ($expectAlias) {
                        $alias = $token->text;
                        $expectAlias = false;
                    } else {
                        $current .= ltrim($token->text, '\\');
                    }

                    continue;
                }

                if ($token->is(T_NS_SEPARATOR)) {
                    $current .= '\\';

                    continue;
                }

                // Group import `use A\{B, C};` — distinct from a trait conflict block `use T { ... }`.
                if ($token->text === '{' && $current !== '' && $tokens[$j - 1]->is(T_NS_SEPARATOR)) {
                    $prefix = rtrim($current, '\\').'\\';
                    $current = '';

                    continue;
                }

                if (in_array($token->text, [',', '}', ';', '{'], true)) {
                    if ($current !== '') {
                        $fullName = $prefix.$current;
                        $segments = explode('\\', $fullName);
                        $statements[] = [$fullName, $alias ?? end($segments), $tokens[$i]->line];
                    }

                    $current = '';
                    $alias = null;

                    if ($token->text === '}') {
                        $prefix = '';
                    }

                    if (in_array($token->text, [';', '{'], true) && $prefix === '') {
                        break;
                    }
                }
            }
        }

        return $statements;
    }

    /**
     * @param  array<string, string>  $aliases
     */
    private static function resolve(string $name, array $aliases): string
    {
        if (str_starts_with($name, '\\')) {
            return ltrim($name, '\\');
        }

        $segments = explode('\\', $name);
        $first = array_shift($segments);

        if (isset($aliases[$first])) {
            return implode('\\', [$aliases[$first], ...$segments]);
        }

        return $name;
    }
}
