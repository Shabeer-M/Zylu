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
            'Cache',
            'Carbon\\Carbon',
            'Carbon\\CarbonImmutable',
            'DB',
            'DateTime',
            'DateTimeImmutable',
            'Illuminate\\Support\\Facades\\Cache',
            'Illuminate\\Support\\Facades\\Date',
            'Illuminate\\Support\\Traits\\Macroable',
            'Log',
        ], $references);
    }

    #[Test]
    public function it_resolves_fully_qualified_facade_aliases_without_imports(): void
    {
        $references = array_keys(SourceScanner::classReferences(self::FIXTURES.'/FullyQualifiedAliasClass.php'));
        sort($references);

        $this->assertSame(['DB', 'Log'], $references);
    }

    #[Test]
    public function it_resolves_an_unqualified_name_against_the_files_own_namespace(): void
    {
        $references = SourceScanner::classReferences(self::FIXTURES.'/ClockRule/SameNamespaceClockConsumer.php');

        $this->assertArrayHasKey('App\\Domain\\Shared\\Time\\Clock', $references, 'Constructor type and return type use Clock without an import.');
    }

    #[Test]
    public function members_and_ternaries_are_not_mistaken_for_class_names(): void
    {
        $references = array_keys(SourceScanner::classReferences(self::FIXTURES.'/ClockRule/ClassConstantTernary.php'));

        $this->assertSame(['App\\Domain\\Shared\\Time\\Limits'], $references);
    }

    #[Test]
    public function imported_aliases_resolve_to_the_imported_class(): void
    {
        $references = SourceScanner::classReferences(self::FIXTURES.'/ClockRule/ImportedAliasClockConsumer.php');

        $this->assertArrayHasKey('App\\Domain\\Shared\\Time\\Clock', $references);
        $this->assertArrayNotHasKey('Tests\\Architecture\\Fixtures\\ClockRule\\BusinessClock', $references);
    }

    #[Test]
    public function an_imported_class_takes_precedence_over_the_files_namespace(): void
    {
        $references = SourceScanner::classReferences(self::FIXTURES.'/ClockRule/UnrelatedImportedClockConsumer.php');

        $this->assertArrayHasKey('Vendor\\Scheduling\\Clock', $references);
        $this->assertArrayNotHasKey('Tests\\Architecture\\Fixtures\\ClockRule\\Clock', $references);
        $this->assertArrayNotHasKey('App\\Domain\\Shared\\Time\\Clock', $references);
    }

    #[Test]
    public function an_unrelated_clock_in_another_namespace_is_not_the_domain_clock(): void
    {
        $references = SourceScanner::classReferences(self::FIXTURES.'/ClockRule/UnrelatedLocalClockConsumer.php');

        $this->assertArrayHasKey('Tests\\Architecture\\Fixtures\\ClockRule\\Local\\Clock', $references);
        $this->assertArrayNotHasKey('App\\Domain\\Shared\\Time\\Clock', $references);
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
            'line 24: now()',
            'line 25: Carbon::now()',
            'line 26: Immutable::today()',
            'line 27: new DateTimeImmutable()',
            'line 28: new DateTime()',
            'line 29: date()',
            'line 30: Date::tomorrow()',
        ], SourceScanner::currentTimeReads(self::FIXTURES.'/ViolatingClass.php'));
    }

    #[Test]
    public function it_detects_every_listed_implicit_time_read_and_sql_clock_function(): void
    {
        $file = self::FIXTURES.'/TimeReadViolations.php';
        $expectedLines = [];

        foreach (file($file) ?: [] as $index => $line) {
            if (str_contains($line, '// flag')) {
                $expectedLines[] = $index + 1;
            }
        }

        $findings = SourceScanner::currentTimeReads($file);
        $reportedLines = array_map(
            static fn (string $finding): int => (int) preg_replace('/^line (\d+):.*$/', '$1', $finding),
            $findings,
        );

        $this->assertCount(24, $expectedLines, 'The fixture is expected to contain 24 annotated violations.');
        $this->assertSame($expectedLines, $reportedLines, "Reported:\n".implode("\n", $findings));
    }

    #[Test]
    public function it_does_not_flag_explicit_dates_methods_or_comments_as_time_reads(): void
    {
        $this->assertSame([], SourceScanner::currentTimeReads(self::FIXTURES.'/CleanClass.php'));
    }

    #[Test]
    public function it_allows_deterministic_construction_from_absolute_dates_and_resetting_formats(): void
    {
        $this->assertSame([], SourceScanner::currentTimeReads(self::FIXTURES.'/TimeReadAllowed.php'));
    }

    #[Test]
    public function laravel_facade_aliases_come_from_the_framework_and_exclude_php_builtins(): void
    {
        $aliases = LayerRules::laravelFacadeAliases();

        $this->assertGreaterThanOrEqual(40, count($aliases));

        foreach (['DB', 'Cache', 'Log', 'Date', 'Eloquent'] as $alias) {
            $this->assertContains($alias, $aliases);
        }

        foreach ($aliases as $alias) {
            $this->assertFalse(class_exists($alias, false) || interface_exists($alias, false), "{$alias} collides with a PHP built-in.");
        }

        $this->assertNotContains('DateTimeImmutable', LayerRules::domainForbidden());
        $this->assertNotContains('InvalidArgumentException', LayerRules::domainForbidden());
    }

    #[Test]
    public function the_domain_rules_reject_facade_aliases_in_every_form(): void
    {
        $violations = LayerRules::violations(self::FIXTURES, LayerRules::domainForbidden(), self::FIXTURES);

        $this->assertContains('ViolatingClass.php:12 uses Cache', $violations);   // use Cache;
        $this->assertContains('ViolatingClass.php:15 uses DB', $violations);      // use DB;
        $this->assertContains('ViolatingClass.php:35 uses Log', $violations);     // \Log::info()
        $this->assertContains('FullyQualifiedAliasClass.php:15 uses DB', $violations);  // \DB::table()
        $this->assertContains('FullyQualifiedAliasClass.php:16 uses Log', $violations); // \Log::info()
    }

    #[Test]
    public function every_layer_rule_set_rejects_the_violating_fixture(): void
    {
        foreach ([
            'domain' => LayerRules::domainForbidden(),
            'application' => LayerRules::applicationForbidden(),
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
            'FullyQualifiedAliasClass.php:15 uses DB',
            'TimeReadViolations.php:13 uses Illuminate\\Support\\Facades\\DB',
            'ViolatingClass.php:11 uses App\\Infrastructure\\Persistence\\Models\\EmployeeModel',
            'ViolatingClass.php:15 uses DB',
        ], $violations);
    }
}
