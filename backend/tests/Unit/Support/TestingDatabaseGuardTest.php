<?php

namespace Tests\Unit\Support;

use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;
use Tests\Support\TestingDatabaseGuard;

class TestingDatabaseGuardTest extends TestCase
{
    #[Test]
    public function the_dedicated_mysql_testing_schema_is_safe(): void
    {
        $this->assertSame([], TestingDatabaseGuard::violations('mysql', 'mysql', 'zylu_ems_testing', false));
    }

    /**
     * @return array<string, array{0: string, 1: ?string, 2: ?string, 3: bool, 4: string}>
     */
    public static function unsafeConfigurations(): array
    {
        return [
            'development database' => ['mysql', 'mysql', 'zylu_ems', false, 'must be exactly "zylu_ems_testing" (got "zylu_ems")'],
            'similar but different name' => ['mysql', 'mysql', 'zylu_ems_testing_old', false, 'got "zylu_ems_testing_old"'],
            'missing database' => ['mysql', 'mysql', null, false, 'got "null"'],
            'sqlite default connection' => ['sqlite', 'sqlite', ':memory:', false, 'default connection must be "mysql"'],
            'mysql name with another driver' => ['mysql', 'mariadb', 'zylu_ems_testing', false, 'driver "mysql"'],
            'cached configuration' => ['mysql', 'mysql', 'zylu_ems_testing', true, 'configuration is cached'],
        ];
    }

    #[Test]
    public function a_url_is_merged_before_the_target_is_judged(): void
    {
        $this->assertSame(
            ['driver' => 'mysql', 'database' => 'zylu_ems'],
            TestingDatabaseGuard::effectiveTarget(['driver' => 'mysql', 'database' => 'zylu_ems_testing', 'url' => 'mysql://127.0.0.1:3306/zylu_ems']),
        );
        $this->assertSame(
            ['driver' => 'mysql', 'database' => 'zylu_ems_testing'],
            TestingDatabaseGuard::effectiveTarget(['driver' => 'mysql', 'database' => 'zylu_ems_testing', 'url' => '']),
        );
    }

    #[Test]
    #[DataProvider('unsafeConfigurations')]
    public function unsafe_configurations_are_rejected_with_a_reason(
        string $default,
        ?string $driver,
        ?string $database,
        bool $cached,
        string $expectedReason,
    ): void {
        $violations = TestingDatabaseGuard::violations($default, $driver, $database, $cached);

        $this->assertNotEmpty($violations);
        $this->assertStringContainsString($expectedReason, implode(' ', $violations));
    }
}
