<?php

namespace Tests\Architecture;

use PHPUnit\Framework\AssertionFailedError;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\SkippedTest;
use Tests\Architecture\Support\SourceScanner;
use Throwable;

/**
 * PR #1 review finding L4: a missing layer directory must make the architecture suite fail,
 * never skip, so a renamed or mistyped directory cannot produce a green suite.
 */
class LayerPresenceTest extends LayerTestCase
{
    /**
     * @return array<string, array{0: string}>
     */
    public static function requiredLayers(): array
    {
        return array_combine(self::REQUIRED_LAYERS, array_map(fn (string $layer) => [$layer], self::REQUIRED_LAYERS));
    }

    #[Test]
    #[DataProvider('requiredLayers')]
    public function every_required_layer_exists_and_contains_php_files(string $layer): void
    {
        $this->assertNotSame([], SourceScanner::phpFilesIn(self::basePath().'/'.$layer), "{$layer} is required.");
    }

    /**
     * @return array<string, array{0: string}>
     */
    public static function missingLayers(): array
    {
        return [
            // Not a case-only variant such as app/domain: on case-insensitive filesystems (macOS default)
            // that resolves to the real app/Domain, which is then scanned normally.
            'mistyped domain' => ['app/Domian'],
            'absent layer' => ['app/DoesNotExist'],
        ];
    }

    #[Test]
    #[DataProvider('missingLayers')]
    public function a_missing_layer_fails_the_guard_instead_of_skipping_it(string $missing): void
    {
        $caught = null;

        try {
            $this->requireLayer($missing);
        } catch (Throwable $throwable) {
            $caught = $throwable;
        }

        $this->assertInstanceOf(AssertionFailedError::class, $caught, 'requireLayer() must fail for a missing layer.');
        $this->assertNotInstanceOf(SkippedTest::class, $caught, 'A missing layer must not be reported as skipped.');
        $this->assertStringContainsString("{$missing} has no PHP files", $caught->getMessage());
    }
}
