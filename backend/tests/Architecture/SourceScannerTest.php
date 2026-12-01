<?php

namespace Tests\Architecture;

use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;
use Tests\Architecture\Support\LayerRules;
use Tests\Architecture\Support\SourceScanner;

/**
 * Proves the guard tooling actually detects violations (and only violations),
 * so the layer guard tests cannot pass vacuously.
 */
class SourceScannerTest extends TestCase
{
    private const FIXTURES = __DIR__.'/Fixtures';

    #[Test]
    public function it_extracts_grouped_aliased_global_trait_and_inline_references(): void
    {
        $references = array_keys(SourceScanner::classReferences(self::FIXTURES.'/ViolatingClass.php'));
        sort($references);

        $this->assertSame([
            'App\\Infrastructure\\Persistence\\Models\\EmployeeModel',
            'Carbon\\Carbon',
            'Carbon\\CarbonImmutable',
            'DB',
            'DateTime',
            'DateTimeImmutable',
            'Illuminate\\Support\\Facades\\Cache',
            'Illuminate\\Support\\Facades\\Date',
            'Illuminate\\Support\\Traits\\Macroable',
        ], $references);
    }

    #[Test]
    public function it_ignores_comments_strings_closure_use_and_trait_conflict_blocks(): void
    {
        $references = array_keys(SourceScanner::classReferences(self::FIXTURES.'/CleanClass.php'));
        sort($references);

        $this->assertSame([
            'App\\Domain\\Shared\\Time\\CalendarDate',
            'DateTimeImmutable',
            'SomeTrait',
        ], $references);
    }

    #[Test]
    public function it_detects_every_form_of_reading_the_current_time(): void
    {
        $this->assertSame([
            'line 23: now()',
            'line 24: Carbon::now()',
            'line 25: Immutable::today()',
            'line 26: new DateTimeImmutable()',
            'line 27: new DateTime()',
            'line 28: date()',
            'line 29: Date::tomorrow()',
        ], SourceScanner::currentTimeReads(self::FIXTURES.'/ViolatingClass.php'));
    }

    #[Test]
    public function it_does_not_flag_explicit_dates_methods_or_comments_as_time_reads(): void
    {
        $this->assertSame([], SourceScanner::currentTimeReads(self::FIXTURES.'/CleanClass.php'));
    }

    #[Test]
    public function every_layer_rule_set_rejects_the_violating_fixture(): void
    {
        foreach ([
            'domain' => LayerRules::DOMAIN_FORBIDDEN,
            'application' => LayerRules::APPLICATION_FORBIDDEN,
            'controller' => LayerRules::CONTROLLER_FORBIDDEN,
        ] as $layer => $rules) {
            $this->assertNotEmpty(
                LayerRules::violations(self::FIXTURES, $rules, self::FIXTURES),
                "The {$layer} rules failed to flag the violating fixture.",
            );
        }
    }

    #[Test]
    public function the_controller_rules_flag_exactly_the_persistence_dependencies(): void
    {
        $violations = LayerRules::violations(self::FIXTURES, LayerRules::CONTROLLER_FORBIDDEN, self::FIXTURES);

        $this->assertSame([
            'ViolatingClass.php:11 uses App\\Infrastructure\\Persistence\\Models\\EmployeeModel',
            'ViolatingClass.php:14 uses DB',
        ], $violations);
    }
}
