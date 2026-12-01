<?php

namespace Tests\Architecture\Support;

/**
 * Dependency rules from docs/ARCHITECTURE.md §2 and docs/TESTING_STRATEGY.md §3.
 * A reference violates a rule when its fully-qualified name starts with a forbidden prefix
 * (prefixes ending in "\\") or equals a forbidden name exactly (global aliases such as DB).
 */
final class LayerRules
{
    /** Domain: pure PHP only — no framework, ORM, Carbon, or outer layers. */
    public const DOMAIN_FORBIDDEN = [
        'Illuminate\\',
        'Laravel\\',
        'Carbon\\',
        'Symfony\\',
        'Database\\',
        'App\\Application\\',
        'App\\Infrastructure\\',
        'App\\Http\\',
        'App\\Models\\',
        'App\\Providers\\',
    ];

    /** Application: may use the Domain; no persistence, HTTP, facades or outer layers. */
    public const APPLICATION_FORBIDDEN = [
        'Illuminate\\Database\\',
        'Illuminate\\Http\\',
        'Illuminate\\Support\\Facades\\',
        'Illuminate\\Foundation\\',
        'Symfony\\Component\\HttpFoundation\\',
        'Laravel\\',
        'App\\Infrastructure\\',
        'App\\Http\\',
        'App\\Models\\',
        'DB',
    ];

    /** Controllers stay thin: no Eloquent models, query builders or DB facade. */
    public const CONTROLLER_FORBIDDEN = [
        'Illuminate\\Database\\',
        'Illuminate\\Support\\Facades\\DB',
        'App\\Models\\',
        'App\\Infrastructure\\Persistence\\',
        'DB',
    ];

    /**
     * @param  list<string>  $forbidden
     * @return list<string> violations formatted as "relative/path.php:line uses Name"
     */
    public static function violations(string $directory, array $forbidden, string $basePath): array
    {
        $violations = [];

        foreach (SourceScanner::phpFilesIn($directory) as $file) {
            foreach (SourceScanner::classReferences($file) as $name => $line) {
                foreach ($forbidden as $rule) {
                    $matches = str_ends_with($rule, '\\') ? str_starts_with($name, $rule) : $name === $rule;

                    if ($matches) {
                        $violations[] = sprintf('%s:%d uses %s', self::relative($file, $basePath), $line, $name);
                    }
                }
            }
        }

        return $violations;
    }

    /**
     * @return list<string>
     */
    public static function currentTimeViolations(string $directory, string $basePath): array
    {
        $violations = [];

        foreach (SourceScanner::phpFilesIn($directory) as $file) {
            foreach (SourceScanner::currentTimeReads($file) as $finding) {
                $violations[] = self::relative($file, $basePath).' '.$finding;
            }
        }

        return $violations;
    }

    private static function relative(string $file, string $basePath): string
    {
        return ltrim(str_replace($basePath, '', $file), '/');
    }
}
