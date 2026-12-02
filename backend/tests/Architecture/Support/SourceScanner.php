<?php

namespace Tests\Architecture\Support;

use PhpToken;
use RecursiveDirectoryIterator;
use RecursiveIteratorIterator;
use SplFileInfo;

/**
 * Token-based static scanner used by the architecture guard tests (docs/TESTING_STRATEGY.md §3).
 *
 * It uses PHP's own tokenizer instead of regular expressions, so comments never produce
 * false positives. For each file it extracts:
 *  - class references: `use` imports (including grouped and aliased imports), trait uses,
 *    fully-qualified names written inline (e.g. `\DB::table()` resolves to "DB"), and unqualified
 *    names in class-name positions, resolved like PHP: import/alias first, else the file's namespace;
 *  - reads of the current time (see currentTimeReads()).
 *
 * Known limitations of static scanning (documented in docs/TESTING_STRATEGY.md §3):
 *  - date strings held in variables or built dynamically cannot be classified, so
 *    `new DateTimeImmutable($input)` is allowed (it is the normal way to parse given input);
 *  - calls made indirectly (callables, `call_user_func`, reflection, variable functions)
 *    and time read inside third-party code are not visible;
 *  - SQL is recognised only inside PHP string literals.
 * The guards are a safety net; the Clock/BusinessDate design (ADR-002 §3) is the primary control.
 */
final class SourceScanner
{
    /** Global functions that always read, or depend on, the current clock or default timezone. */
    private const ALWAYS_CLOCK_FUNCTIONS = [
        'now', 'today', 'date', 'time', 'microtime', 'hrtime', 'gmdate', 'idate',
        'getdate', 'localtime', 'gettimeofday', 'mktime', 'gmmktime',
    ];

    /** Global functions that read the clock unless given an absolute date literal. */
    private const PARSING_CLOCK_FUNCTIONS = ['strtotime', 'date_create', 'date_create_immutable'];

    private const DATETIME_CLASSES = ['DateTime', 'DateTimeImmutable'];

    /** Names in class-name positions that are not classes (special names and built-in types). */
    private const NON_CLASS_NAMES = [
        'self', 'static', 'parent', 'int', 'float', 'string', 'bool', 'array', 'callable',
        'iterable', 'object', 'mixed', 'void', 'never', 'null', 'false', 'true',
    ];

    private const CARBON_CLASSES = [
        'Carbon\\Carbon',
        'Carbon\\CarbonImmutable',
        'Illuminate\\Support\\Carbon',
        'Illuminate\\Support\\Facades\\Date',
        'Date', // global facade alias
    ];

    /** Carbon factories that always use the current time (fully or for missing parts). */
    private const CARBON_ALWAYS_CLOCK = [
        'now', 'today', 'tomorrow', 'yesterday', 'createfromtime', 'createfromdate', 'createmidnightdate',
    ];

    /** Carbon factories that read the clock unless given an absolute date literal. */
    private const CARBON_PARSING = ['parse', 'make'];

    /** Absolute dates: Y-m-d with optional time, fraction and offset/Z/UTC, or a Unix timestamp "@123". */
    private const ABSOLUTE_DATE = '/^(?:\d{4}-\d{2}-\d{2}(?:[T ]\d{2}:\d{2}(?::\d{2}(?:\.\d{1,6})?)?)?(?:Z|[+-]\d{2}:?\d{2}| UTC)?|@-?\d+)$/i';

    /** SQL functions that always read the database server clock. */
    private const SQL_ALWAYS_CLOCK = '/\b(?:CURDATE|CURTIME|SYSDATE|UTC_DATE|UTC_TIME|UTC_TIMESTAMP)\s*\(|\bCURRENT_(?:DATE|TIME|TIMESTAMP)\b/i';

    /** NOW(): flagged when written in upper case or inside a string that looks like SQL. */
    private const SQL_NOW_UPPER = '/\bNOW\s*\(/';

    private const SQL_NOW_ANY_CASE = '/\bnow\s*\(/i';

    private const SQL_KEYWORDS = '/\b(?:select|where|insert|update|delete|values|interval|having|between|date_sub|date_add|timestampdiff|order\s+by|group\s+by)\b/i';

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

        // Unqualified/relative class names resolve like PHP does: an import or alias first, otherwise
        // the file's own namespace (so `Clock` inside App\Domain\Shared\Time is that namespace's Clock).
        $aliases = self::importAliases($tokens);
        $namespace = self::declaredNamespace($tokens);

        foreach (self::unqualifiedClassNamePositions($tokens) as $index) {
            $name = self::resolveAgainstNamespace($tokens[$index]->text, $aliases, $namespace);
            $references[$name] ??= $tokens[$index]->line;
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

            // Global function calls: now(), \strtotime('+1 day'), date_create(), ...
            if ($token->is([T_STRING, T_NAME_FULLY_QUALIFIED])
                && $next?->text === '('
                && ! ($previous !== null && $previous->is([T_OBJECT_OPERATOR, T_NULLSAFE_OBJECT_OPERATOR, T_DOUBLE_COLON, T_FUNCTION, T_NEW, T_CONST]))
            ) {
                $function = strtolower(ltrim($token->text, '\\'));
                $readsClock = in_array($function, self::ALWAYS_CLOCK_FUNCTIONS, true)
                    || (in_array($function, self::PARSING_CLOCK_FUNCTIONS, true) && ! self::firstArgumentIsAbsoluteDate($tokens, $i + 1));

                if ($readsClock) {
                    $findings[] = sprintf('line %d: %s()', $token->line, ltrim($token->text, '\\'));
                }
            }

            // Static factories: Carbon::now(), Carbon::parse('today'), DateTimeImmutable::createFromFormat('Y-m-d', ...), ...
            if ($token->is([T_STRING, T_NAME_QUALIFIED, T_NAME_FULLY_QUALIFIED])
                && $next?->is(T_DOUBLE_COLON)
                && ($tokens[$i + 2] ?? null)?->is(T_STRING)
                && ($tokens[$i + 3] ?? null)?->text === '('
            ) {
                $class = self::resolve($token->text, $aliases);
                $method = strtolower($tokens[$i + 2]->text);

                if (self::staticCallReadsClock($class, $method, $tokens, $i + 3)) {
                    $findings[] = sprintf('line %d: %s::%s()', $token->line, $token->text, $tokens[$i + 2]->text);
                }
            }

            // new DateTime / new DateTimeImmutable(...) without an absolute date literal
            if ($token->is(T_NEW)
                && $next !== null
                && $next->is([T_STRING, T_NAME_QUALIFIED, T_NAME_FULLY_QUALIFIED])
                && in_array(self::resolve($next->text, $aliases), self::DATETIME_CLASSES, true)
            ) {
                $hasArguments = ($tokens[$i + 2] ?? null)?->text === '(';

                if (! $hasArguments || ! self::firstArgumentIsAbsoluteDate($tokens, $i + 2)) {
                    $findings[] = sprintf('line %d: new %s()', $token->line, ltrim($next->text, '\\'));
                }
            }

            // SQL inside string literals: CURDATE(), NOW(), CURRENT_TIMESTAMP, ...
            if ($token->is([T_CONSTANT_ENCAPSED_STRING, T_ENCAPSED_AND_WHITESPACE]) && self::sqlReadsClock($token->text)) {
                $findings[] = sprintf('line %d: SQL clock function in string', $token->line);
            }
        }

        return $findings;
    }

    /**
     * @param  list<PhpToken>  $tokens
     */
    private static function staticCallReadsClock(string $class, string $method, array $tokens, int $openParenthesis): bool
    {
        $isCarbon = in_array($class, self::CARBON_CLASSES, true);
        $isDateTime = in_array($class, self::DATETIME_CLASSES, true);

        if ($isCarbon && in_array($method, self::CARBON_ALWAYS_CLOCK, true)) {
            return true;
        }

        if ($isCarbon && in_array($method, self::CARBON_PARSING, true)) {
            return ! self::firstArgumentIsAbsoluteDate($tokens, $openParenthesis);
        }

        if ($isCarbon && $method === 'create') {
            return ($tokens[$openParenthesis + 1] ?? null)?->text === ')';
        }

        if (($isCarbon || $isDateTime) && $method === 'createfromformat') {
            // Without "!" or "|" in the format, fields missing from the format are taken from the current time.
            $format = self::firstArgumentLiteral($tokens, $openParenthesis);

            return $format !== null && ! str_starts_with($format, '!') && ! str_contains($format, '|');
        }

        return false;
    }

    /**
     * @param  list<PhpToken>  $tokens
     */
    private static function firstArgumentIsAbsoluteDate(array $tokens, int $openParenthesis): bool
    {
        $first = $tokens[$openParenthesis + 1] ?? null;

        if ($first === null || $first->text === ')') {
            return false; // no argument: defaults to "now"
        }

        $literal = self::firstArgumentLiteral($tokens, $openParenthesis);

        if ($literal === null) {
            return true; // dynamic value (variable/expression): cannot be classified statically, allowed
        }

        return preg_match(self::ABSOLUTE_DATE, trim($literal)) === 1;
    }

    /**
     * The first argument when it is a single plain string literal (named arguments allowed), else null.
     *
     * @param  list<PhpToken>  $tokens
     */
    private static function firstArgumentLiteral(array $tokens, int $openParenthesis): ?string
    {
        $index = $openParenthesis + 1;

        if (($tokens[$index] ?? null)?->is(T_STRING) && ($tokens[$index + 1] ?? null)?->text === ':') {
            $index += 2; // named argument, e.g. datetime: 'now'
        }

        $candidate = $tokens[$index] ?? null;
        $after = $tokens[$index + 1] ?? null;

        if ($candidate === null || ! $candidate->is(T_CONSTANT_ENCAPSED_STRING) || ! in_array($after?->text, [',', ')'], true)) {
            return null;
        }

        return substr($candidate->text, 1, -1);
    }

    private static function sqlReadsClock(string $literal): bool
    {
        if (preg_match(self::SQL_ALWAYS_CLOCK, $literal) === 1 || preg_match(self::SQL_NOW_UPPER, $literal) === 1) {
            return true;
        }

        return preg_match(self::SQL_NOW_ANY_CASE, $literal) === 1 && preg_match(self::SQL_KEYWORDS, $literal) === 1;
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
     * @param  list<PhpToken>  $tokens
     */
    private static function declaredNamespace(array $tokens): string
    {
        foreach ($tokens as $index => $token) {
            if ($token->is(T_NAMESPACE) && ($tokens[$index + 1] ?? null)?->is([T_STRING, T_NAME_QUALIFIED])) {
                return $tokens[$index + 1]->text;
            }
        }

        return '';
    }

    /**
     * Indexes of unqualified or relative names (T_STRING / T_NAME_QUALIFIED) that stand for a class:
     * after new/extends/implements/instanceof/catch or an attribute opener, before `::`, in a
     * parameter or property type (a type chain ending in a variable) and in a return type (after `):`).
     * Declarations, use statements, function calls and constants are not class-name positions.
     *
     * @param  list<PhpToken>  $tokens
     * @return list<int>
     */
    private static function unqualifiedClassNamePositions(array $tokens): array
    {
        $positions = [];
        $inHeritageList = false;
        $count = count($tokens);

        for ($i = 0; $i < $count; $i++) {
            $token = $tokens[$i];

            if ($token->is([T_EXTENDS, T_IMPLEMENTS])) {
                $inHeritageList = true;
            } elseif ($token->text === '{') {
                $inHeritageList = false;
            }

            if (! $token->is([T_STRING, T_NAME_QUALIFIED]) || in_array(strtolower($token->text), self::NON_CLASS_NAMES, true)) {
                continue;
            }

            $previous = $tokens[$i - 1] ?? null;
            $next = $tokens[$i + 1] ?? null;

            // A name after `::`, `->` or `?->` is a member (constant, property, method), never a class.
            if ($previous !== null && $previous->is([T_DOUBLE_COLON, T_OBJECT_OPERATOR, T_NULLSAFE_OBJECT_OPERATOR])) {
                continue;
            }

            $isClassName = ($previous !== null && $previous->is([T_NEW, T_EXTENDS, T_IMPLEMENTS, T_INSTANCEOF, T_ATTRIBUTE]))
                || ($inHeritageList && $previous?->text === ',')
                || ($previous?->text === '(' && ($tokens[$i - 2] ?? null)?->is(T_CATCH))
                || ($next !== null && $next->is(T_DOUBLE_COLON))
                || self::endsInVariable($tokens, $i)
                || self::isReturnType($tokens, $i);

            if ($isClassName) {
                $positions[] = $i;
            }
        }

        return $positions;
    }

    /**
     * True when the tokens after $index continue a type chain (`|`, `&`, `)`, names, `...`)
     * that ends in a variable: a parameter, promoted-property, property or catch type. A `?` is not
     * part of the chain: PHP's nullable marker precedes the type, so `X ? $a : $b` is a ternary.
     *
     * @param  list<PhpToken>  $tokens
     */
    private static function endsInVariable(array $tokens, int $index): bool
    {
        for ($j = $index + 1; isset($tokens[$j]); $j++) {
            if ($tokens[$j]->is(T_VARIABLE)) {
                return true;
            }

            if (! ($tokens[$j]->is([T_STRING, T_NAME_QUALIFIED, T_NAME_FULLY_QUALIFIED, T_ELLIPSIS])
                || in_array($tokens[$j]->text, ['|', '&', ')'], true))) {
                return false;
            }
        }

        return false;
    }

    /**
     * True when the tokens before $index are a return-type chain introduced by `):`.
     *
     * @param  list<PhpToken>  $tokens
     */
    private static function isReturnType(array $tokens, int $index): bool
    {
        for ($j = $index - 1; $j > 0; $j--) {
            if ($tokens[$j]->text === ':') {
                return $tokens[$j - 1]->text === ')';
            }

            if (! ($tokens[$j]->is([T_STRING, T_NAME_QUALIFIED, T_NAME_FULLY_QUALIFIED])
                || in_array($tokens[$j]->text, ['|', '&', '?'], true))) {
                return false;
            }
        }

        return false;
    }

    /**
     * @param  array<string, string>  $aliases
     */
    private static function resolveAgainstNamespace(string $name, array $aliases, string $namespace): string
    {
        $segments = explode('\\', $name);

        if (isset($aliases[$segments[0]])) {
            return implode('\\', [$aliases[$segments[0]], ...array_slice($segments, 1)]);
        }

        return $namespace === '' ? $name : $namespace.'\\'.$name;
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
