<?php

namespace Tests\Architecture;

use PHPUnit\Framework\TestCase;
use Tests\Architecture\Support\SourceScanner;

/**
 * Base for layer guard tests. A layer directory that does not exist yet is reported as
 * SKIPPED (with the milestone that introduces it) instead of passing over zero files.
 */
abstract class LayerTestCase extends TestCase
{
    protected static function basePath(): string
    {
        return dirname(__DIR__, 2);
    }

    protected function requireLayer(string $relativeDirectory, string $introducedIn): string
    {
        $directory = self::basePath().'/'.$relativeDirectory;

        if (SourceScanner::phpFilesIn($directory) === []) {
            $this->markTestSkipped("{$relativeDirectory} has no PHP files yet (introduced in {$introducedIn}).");
        }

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
