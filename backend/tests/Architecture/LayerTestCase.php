<?php

namespace Tests\Architecture;

use PHPUnit\Framework\TestCase;
use Tests\Architecture\Support\SourceScanner;

/**
 * Base for layer guard tests.
 *
 * Every guarded layer is mandatory (PR #1 review finding L4, fixed in M2): a missing or empty
 * layer directory FAILS the guard. Skipping would let a renamed or mistyped directory
 * (e.g. app/domain) produce a green suite while nothing is actually checked.
 */
abstract class LayerTestCase extends TestCase
{
    /** Layers that must exist and contain PHP files. */
    public const REQUIRED_LAYERS = ['app/Domain', 'app/Application', 'app/Infrastructure', 'app/Http'];

    protected static function basePath(): string
    {
        return dirname(__DIR__, 2);
    }

    protected function requireLayer(string $relativeDirectory): string
    {
        $directory = self::basePath().'/'.$relativeDirectory;

        $this->assertNotSame(
            [],
            SourceScanner::phpFilesIn($directory),
            "{$relativeDirectory} has no PHP files. The architecture guard cannot check a missing layer, so it fails instead of skipping.",
        );

        return $directory;
    }

    /**
     * @param  list<string>  $violations
     */
    protected function assertNoViolations(array $violations, string $rule): void
    {
        $this->assertSame([], $violations, $rule."\n".implode("\n", $violations));
    }
}
