<?php

namespace Tests\Feature\Database;

use App\Application\Shared\BusinessDate;
use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Employee\Services\LongServiceHighlightPolicy;
use App\Domain\Shared\Time\CalendarDate;
use App\Domain\Shared\Time\Clock;
use App\Infrastructure\Persistence\Models\User;
use Database\Seeders\AdminUserSeeder;
use Database\Seeders\BoundaryEmployeeSeeder;
use Database\Seeders\DatabaseSeeder;
use Database\Seeders\DepartmentSeeder;
use Database\Seeders\EmployeeSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use RuntimeException;
use Tests\Support\Clock\FixedClock;
use Tests\TestCase;

/**
 * DATABASE_DESIGN §7 seeders, run only against zylu_ems_testing (M3 decision D4).
 */
class SeederTest extends TestCase
{
    use RefreshDatabase;

    private const STRONG_PASSWORD = 'Correct-Horse-Battery-42';

    protected function setUp(): void
    {
        parent::setUp();

        $this->useBusinessDate('2026-12-01');
    }

    #[Test]
    public function the_department_seeder_creates_the_eight_departments_idempotently(): void
    {
        $this->seed(DepartmentSeeder::class);
        $this->seed(DepartmentSeeder::class);

        $this->assertSame(
            ['Design', 'Engineering', 'Finance', 'Human Resources', 'Marketing', 'Operations', 'Product', 'Sales'],
            DB::table('departments')->orderBy('name')->pluck('name')->all(),
        );
        $this->assertSame(0, DB::table('departments')->whereNull('description')->count());
    }

    #[Test]
    public function the_employee_seeder_creates_sixty_deterministic_employees_idempotently(): void
    {
        $this->seed(DepartmentSeeder::class);
        $this->seed(EmployeeSeeder::class);
        $first = DB::table('employees')->orderBy('employee_code')->get(['employee_code', 'email', 'joining_date', 'status'])->all();
        $this->seed(EmployeeSeeder::class);

        $this->assertSame(60, DB::table('employees')->count());
        $this->assertSame('ZYL-0001', DB::table('employees')->min('employee_code'));
        $this->assertSame('ZYL-0060', DB::table('employees')->max('employee_code'));
        $this->assertSame(48, DB::table('employees')->where('status', 'active')->count(), 'Exactly 80% active.');
        $this->assertSame(8, DB::table('employees')->distinct()->count('department_id'), 'Spread across all departments.');
        $this->assertEquals($first, DB::table('employees')->orderBy('employee_code')->get(['employee_code', 'email', 'joining_date', 'status'])->all(), 'Re-seeding is idempotent and deterministic.');
    }

    #[Test]
    public function seeded_joining_dates_are_within_twelve_years_and_never_after_the_business_date(): void
    {
        $this->seed(DepartmentSeeder::class);
        $this->seed(EmployeeSeeder::class);

        $this->assertLessThanOrEqual('2026-12-01', DB::table('employees')->max('joining_date'));
        $this->assertGreaterThanOrEqual('2014-12-01', DB::table('employees')->min('joining_date'));
    }

    /**
     * PR #3 review, Finding 4: every boundary fixture derives from the database cutoff
     * today.subYearsRolling(5) (ADR-002 §4), so the seeded joining date of BND-CUTOFF is the
     * first date that is NOT highlighted and the day before it is the last that is.
     *
     * @return array<string, array{0: string, 1: string, 2: string, 3: string, 4: bool}>
     */
    public static function boundaryEmployees(): array
    {
        // business date, code => joining date, status, highlighted on that business date
        return [
            '2026-12-01 cutoff' => ['2026-12-01', 'BND-CUTOFF', '2021-12-01', 'active', false],
            '2026-12-01 cutoff - 1 day' => ['2026-12-01', 'BND-CUTOFF-MINUS-1D', '2021-11-30', 'active', true],
            '2026-12-01 cutoff + 1 day' => ['2026-12-01', 'BND-CUTOFF-PLUS-1D', '2021-12-02', 'active', false],
            '2026-12-01 cutoff - 1 year' => ['2026-12-01', 'BND-CUTOFF-MINUS-1Y', '2020-12-01', 'active', true],
            '2026-12-01 cutoff + 1 year' => ['2026-12-01', 'BND-CUTOFF-PLUS-1Y', '2022-12-01', 'active', false],
            '2026-12-01 inactive, cutoff - 3 years' => ['2026-12-01', 'BND-INACTIVE-OLD', '2018-12-01', 'inactive', false],
            '2026-12-01 inactive, cutoff + 3 years' => ['2026-12-01', 'BND-INACTIVE-NEW', '2024-12-01', 'inactive', false],
            '2026-12-01 fixed leap-day joiner' => ['2026-12-01', 'BND-LEAP-DAY', '2020-02-29', 'active', true],

            // 29 Feb business date: the rolling cutoff is 1 March, not the clamped 28 February.
            '2028-02-29 cutoff' => ['2028-02-29', 'BND-CUTOFF', '2023-03-01', 'active', false],
            '2028-02-29 cutoff - 1 day' => ['2028-02-29', 'BND-CUTOFF-MINUS-1D', '2023-02-28', 'active', true],
            '2028-02-29 cutoff + 1 day' => ['2028-02-29', 'BND-CUTOFF-PLUS-1D', '2023-03-02', 'active', false],
            '2028-02-29 cutoff - 1 year' => ['2028-02-29', 'BND-CUTOFF-MINUS-1Y', '2022-03-01', 'active', true],
            '2028-02-29 cutoff + 1 year' => ['2028-02-29', 'BND-CUTOFF-PLUS-1Y', '2024-03-01', 'active', false],
            '2028-02-29 inactive, cutoff - 3 years' => ['2028-02-29', 'BND-INACTIVE-OLD', '2020-03-01', 'inactive', false],
            '2028-02-29 inactive, cutoff + 3 years' => ['2028-02-29', 'BND-INACTIVE-NEW', '2026-03-01', 'inactive', false],
            '2028-02-29 fixed leap-day joiner' => ['2028-02-29', 'BND-LEAP-DAY', '2020-02-29', 'active', true],
        ];
    }

    #[Test]
    #[DataProvider('boundaryEmployees')]
    public function boundary_employees_are_derived_from_the_highlight_cutoff(string $today, string $code, string $joining, string $status, bool $highlighted): void
    {
        $this->useBusinessDate($today);
        $this->seed(DepartmentSeeder::class);
        $this->seed(BoundaryEmployeeSeeder::class);

        $row = DB::table('employees')->where('employee_code', $code)->first(['joining_date', 'status']);

        $this->assertNotNull($row, "{$code} was not seeded.");
        $this->assertSame($joining, $row->joining_date);
        $this->assertSame($status, $row->status);
        $this->assertSame($highlighted, (new LongServiceHighlightPolicy)->isHighlighted(
            EmploymentStatus::from($row->status),
            CalendarDate::fromString($row->joining_date),
            CalendarDate::fromString($today),
        ));
    }

    /**
     * @return array<string, array{0: string}>
     */
    public static function businessDates(): array
    {
        return ['ordinary day' => ['2026-12-01'], '29 February' => ['2028-02-29']];
    }

    #[Test]
    #[DataProvider('businessDates')]
    public function the_cutoff_fixture_is_the_repository_filter_cutoff_and_seeding_is_idempotent(string $today): void
    {
        $this->useBusinessDate($today);
        $this->seed(DepartmentSeeder::class);
        $this->seed(BoundaryEmployeeSeeder::class);
        $this->seed(BoundaryEmployeeSeeder::class);

        $cutoff = (new LongServiceHighlightPolicy)->qualifyingJoinedBefore(CalendarDate::fromString($today))->toString();

        $this->assertSame(8, DB::table('employees')->where('employee_code', 'like', 'BND-%')->count());
        $this->assertSame($cutoff, DB::table('employees')->where('employee_code', 'BND-CUTOFF')->value('joining_date'));
        $this->assertSame(
            ['BND-CUTOFF-MINUS-1D', 'BND-CUTOFF-MINUS-1Y', 'BND-LEAP-DAY'],
            DB::table('employees')->where('employee_code', 'like', 'BND-%')
                ->where('status', 'active')->where('joining_date', '<', $cutoff)
                ->orderBy('employee_code')->pluck('employee_code')->all(),
            'Exactly the fixtures before the cutoff match the highlighted=true filter.',
        );
    }

    #[Test]
    public function the_admin_seeder_is_skipped_outside_production_when_not_configured(): void
    {
        $this->configureAdmin(null, null);

        $this->seed(AdminUserSeeder::class);

        $this->assertSame(0, User::query()->count());
    }

    #[Test]
    public function the_admin_seeder_provisions_a_hashed_administrator_idempotently(): void
    {
        $this->configureAdmin('Admin@Example.com', self::STRONG_PASSWORD);

        $this->seed(AdminUserSeeder::class);
        $this->seed(AdminUserSeeder::class);

        $users = User::query()->get();
        $this->assertCount(1, $users);
        $this->assertSame('admin@example.com', $users[0]->email);
        $this->assertSame('HR Admin', $users[0]->name);
        $this->assertNotSame(self::STRONG_PASSWORD, DB::table('users')->value('password'), 'Never stored in plain text.');
        $this->assertTrue(Hash::check(self::STRONG_PASSWORD, (string) DB::table('users')->value('password')));
    }

    #[Test]
    public function the_admin_seeder_hashes_the_exact_password_and_trims_only_email_and_name(): void
    {
        // PR #3 review, Finding 3: surrounding spaces are part of the password, never trimmed away.
        $padded = '  '.self::STRONG_PASSWORD.' ';
        $this->configureAdmin('  Admin@Example.com  ', $padded, '  HR Lead  ');

        $this->seed(AdminUserSeeder::class);

        $user = User::query()->sole();
        $hash = (string) DB::table('users')->value('password');
        $this->assertSame('admin@example.com', $user->email);
        $this->assertSame('HR Lead', $user->name);
        $this->assertTrue(Hash::check($padded, $hash), 'The exact configured password is hashed.');
        $this->assertFalse(Hash::check(self::STRONG_PASSWORD, $hash), 'A trimmed password must not authenticate.');
    }

    /**
     * @return array<string, array{0: ?string, 1: string}>
     */
    public static function blankAdminPasswords(): array
    {
        return [
            'spaces with an email' => ['admin@example.com', str_repeat(' ', 16)],
            'tabs and newlines with an email' => ['admin@example.com', "\t\n \t\n \t\n \t\n \t\n"],
            'spaces without an email' => [null, str_repeat(' ', 16)],
        ];
    }

    #[Test]
    #[DataProvider('blankAdminPasswords')]
    public function the_admin_seeder_refuses_a_whitespace_only_password_explicitly(?string $email, string $password): void
    {
        $this->configureAdmin($email, $password);

        try {
            $this->seed(AdminUserSeeder::class);
            $this->fail('A whitespace-only administrator password was accepted or silently skipped.');
        } catch (RuntimeException $exception) {
            $this->assertSame('SEED_ADMIN_PASSWORD must not be blank or whitespace-only.', $exception->getMessage());
        }

        $this->assertSame(0, User::query()->count());
    }

    /**
     * @return array<string, array{0: ?string, 1: ?string}>
     */
    public static function unsafeAdminConfigurations(): array
    {
        return [
            'default word "password"' => ['admin@example.com', 'password'],
            'too short' => ['admin@example.com', 'Sh0rt-pw!'],
            'common default "changeme" padded' => ['admin@example.com', 'CHANGEME'],
            'password equals the email' => ['admin@example.com', 'admin@example.com'],
            'password without email' => [null, self::STRONG_PASSWORD],
            'email without password' => ['admin@example.com', null],
            'invalid email' => ['not-an-email', self::STRONG_PASSWORD],
        ];
    }

    #[Test]
    #[DataProvider('unsafeAdminConfigurations')]
    public function the_admin_seeder_refuses_unsafe_configuration_in_every_environment(?string $email, ?string $password): void
    {
        $this->configureAdmin($email, $password);

        try {
            $this->seed(AdminUserSeeder::class);
            $this->fail('An unsafe administrator configuration was accepted.');
        } catch (RuntimeException $exception) {
            if ($password !== null) {
                $this->assertStringNotContainsString($password, $exception->getMessage(), 'The password is never echoed.');
            }
        }

        $this->assertSame(0, User::query()->count());
    }

    #[Test]
    public function the_admin_seeder_refuses_to_run_unconfigured_in_production(): void
    {
        $this->configureAdmin(null, null);
        $this->app->detectEnvironment(fn () => 'production');

        try {
            $this->expectException(RuntimeException::class);
            $this->expectExceptionMessage('SEED_ADMIN_EMAIL and SEED_ADMIN_PASSWORD are required in production');

            // Invoked directly: `db:seed` itself asks for confirmation in production and, without a
            // TTY, declines before any seeder runs. That prompt is Laravel's; this tests the seeder.
            (new AdminUserSeeder)->setContainer($this->app)->__invoke();
        } finally {
            $this->app->detectEnvironment(fn () => 'testing');
        }
    }

    #[Test]
    public function the_database_seeder_runs_every_seeder_and_creates_no_unconfigured_admin(): void
    {
        $this->configureAdmin(null, null);

        $this->seed(DatabaseSeeder::class);

        $this->assertSame(8, DB::table('departments')->count());
        $this->assertSame(68, DB::table('employees')->count(), '60 demo + 8 boundary employees.');
        $this->assertSame(0, User::query()->count());
    }

    private function useBusinessDate(string $date): void
    {
        $this->app->instance(Clock::class, FixedClock::on($date));
        $this->app->forgetInstance(BusinessDate::class);
    }

    private function configureAdmin(?string $email, ?string $password, string $name = 'HR Admin'): void
    {
        config([
            'seeding.admin.name' => $name,
            'seeding.admin.email' => $email,
            'seeding.admin.password' => $password,
        ]);
    }
}
