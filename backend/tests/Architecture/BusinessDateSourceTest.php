<?php

namespace Tests\Architecture;

use App\Application\Shared\BusinessDate;
use App\Domain\Shared\Time\Clock;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use Tests\Architecture\Support\LayerRules;
use Tests\Architecture\Support\SourceScanner;

/**
 * docs/adr/ADR-002 §3 and §9: Domain, Application and Http never read the current time, and
 * only the request-scoped BusinessDate may depend on the Clock. Infrastructure is exempt:
 * SystemClock implements Clock and DomainServiceProvider binds it.
 */
class BusinessDateSourceTest extends LayerTestCase
{
    /**
     * @return array<string, array{0: string}>
     */
    public static function businessLayers(): array
    {
        return [
            'Domain' => ['app/Domain'],
            'Application' => ['app/Application'],
            'Http' => ['app/Http'],
        ];
    }

    #[Test]
    #[DataProvider('businessLayers')]
    public function business_layers_never_read_the_current_time(string $directory): void
    {
        $layer = $this->requireLayer($directory);

        $this->assertNoViolations(
            LayerRules::currentTimeViolations($layer, self::basePath()),
            "{$directory} must not read the current time (now(), Carbon::now(), new DateTime(), date(), ...).",
        );
    }

    #[Test]
    #[DataProvider('businessLayers')]
    public function only_business_date_depends_on_the_clock(string $directory): void
    {
        $layer = $this->requireLayer($directory);
        $violations = self::clockDependencies($layer, self::basePath());

        $this->assertNoViolations(
            $violations,
            'Only '.BusinessDate::class." may depend on the Clock in {$directory}; inject BusinessDate instead so one operation sees one date.",
        );
    }

    /**
     * CodeRabbit review on PR #2: a class in App\Domain\Shared\Time can use Clock without an import.
     * Imported aliases of the real Clock are flagged too; unrelated classes named Clock are not.
     */
    #[Test]
    public function the_clock_rule_catches_same_namespace_and_aliased_dependencies_only(): void
    {
        $fixtures = __DIR__.'/Fixtures/ClockRule';

        $this->assertSame([
            'ImportedAliasClockConsumer.php depends on '.Clock::class,
            'SameNamespaceClockConsumer.php depends on '.Clock::class,
        ], self::clockDependencies($fixtures, $fixtures));
    }

    #[Test]
    public function the_single_allowed_clock_consumer_really_uses_it(): void
    {
        // Guards the allow-list above: if BusinessDate stopped depending on Clock, the exemption would be stale.
        $references = SourceScanner::classReferences(self::basePath().'/app/Application/Shared/BusinessDate.php');

        $this->assertArrayHasKey(Clock::class, $references);
    }

    /**
     * Files under $directory (except the approved BusinessDate) that depend on the Clock abstraction.
     *
     * @return list<string>
     */
    private static function clockDependencies(string $directory, string $basePath): array
    {
        $allowed = self::basePath().'/app/Application/Shared/BusinessDate.php';
        $violations = [];

        foreach (SourceScanner::phpFilesIn($directory) as $file) {
            if ($file === $allowed) {
                continue;
            }

            if (isset(SourceScanner::classReferences($file)[Clock::class])) {
                $violations[] = ltrim(str_replace($basePath, '', $file), '/').' depends on '.Clock::class;
            }
        }

        return $violations;
    }
}
