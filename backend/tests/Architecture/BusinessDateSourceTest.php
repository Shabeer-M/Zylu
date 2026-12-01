<?php

namespace Tests\Architecture;

use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Tests\Architecture\Support\LayerRules;

/**
 * docs/adr/ADR-002 §9: Domain, Application and Http never read the current time; "today"
 * comes only from the request-scoped BusinessDate (backed by the Clock, built in M2).
 *
 * The companion rule "only BusinessDate may type-hint Clock" is added in M2 together
 * with those classes.
 */
class BusinessDateSourceTest extends LayerTestCase
{
    /**
     * @return array<string, array{0: string, 1: string}>
     */
    public static function businessLayers(): array
    {
        return [
            'Domain' => ['app/Domain', 'M2'],
            'Application' => ['app/Application', 'M2'],
            'Http' => ['app/Http', 'M1'],
        ];
    }

    #[Test]
    #[DataProvider('businessLayers')]
    public function business_layers_never_read_the_current_time(string $directory, string $introducedIn): void
    {
        $layer = $this->requireLayer($directory, $introducedIn);

        $this->assertNoViolations(
            LayerRules::currentTimeViolations($layer, self::basePath()),
            "{$directory} must not read the current time (now(), Carbon::now(), new DateTime(), date(), ...).",
        );
    }
}
