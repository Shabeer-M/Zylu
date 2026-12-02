<?php

namespace Tests\Feature\Persistence;

use App\Domain\Employee\Entities\Employee;
use App\Domain\Employee\Enums\EmployeeSort;
use App\Domain\Employee\Enums\EmploymentStatus;
use App\Domain\Employee\Repositories\EmployeeRepository;
use App\Domain\Employee\Services\LongServiceHighlightPolicy;
use App\Domain\Employee\ValueObjects\EmployeeCriteria;
use App\Domain\Employee\ValueObjects\HighlightFilter;
use App\Domain\Shared\Pagination\PageRequest;
use App\Domain\Shared\Time\CalendarDate;
use App\Infrastructure\Persistence\Models\DepartmentModel;
use DateTimeImmutable;
use DateTimeZone;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use PHPUnit\Framework\Attributes\Test;
use Tests\TestCase;

/**
 * ADR-002 §6 (database level): the REAL repository query for highlighted=true / false must return
 * exactly the employees the M2 policy marks highlighted / not highlighted, for active and inactive
 * employees, across leap, non-leap and century dates. The cutoff comes from the policy, so the
 * repository never re-implements the rule.
 */
class HighlightedFilterEquivalenceTest extends TestCase
{
    use RefreshDatabase;

    private const WINDOW_DAYS = 45;

    #[Test]
    public function the_sql_filter_matches_the_domain_policy_for_every_boundary(): void
    {
        $policy = new LongServiceHighlightPolicy;
        $todays = $this->todays();

        $rows = $this->seedRowsAroundCutoffs($policy, $todays);
        $this->assertGreaterThan(1_000, count($rows), 'Enough rows on both sides of every cutoff.');

        $repository = $this->app->make(EmployeeRepository::class);
        $checks = 0;

        foreach ($todays as $today) {
            $cutoff = $policy->qualifyingJoinedBefore($today);

            $expectedTrue = [];
            $expectedFalse = [];
            foreach ($rows as $id => [$joining, $status]) {
                $policy->isHighlighted($status, $joining, $today) ? $expectedTrue[] = $id : $expectedFalse[] = $id;
            }

            $actualTrue = $this->ids($repository, new HighlightFilter(true, $cutoff));
            $actualFalse = $this->ids($repository, new HighlightFilter(false, $cutoff));

            $this->assertSame($expectedTrue, $actualTrue, "highlighted=true differs from the policy on {$today}");
            $this->assertSame($expectedFalse, $actualFalse, "highlighted=false differs from the policy on {$today}");
            $this->assertSame([], array_intersect($actualTrue, $actualFalse), "The two filters overlap on {$today}");
            $this->assertCount(count($rows), [...$actualTrue, ...$actualFalse], "The two filters do not cover every row on {$today}");
            $checks++;
        }

        $this->assertSame(count($todays), $checks);
    }

    /**
     * Every day 20 Feb - 5 Mar in 2023 (non-leap), 2024 (leap), 2025 (non-leap) and 2028 (leap),
     * a mid-year exact-five-years / five-years-plus-one-day pair, and the century non-leap 2100.
     *
     * @return list<CalendarDate>
     */
    private function todays(): array
    {
        $todays = [];

        foreach ([2023, 2024, 2025, 2028] as $year) {
            for ($day = $this->date("{$year}-02-20"); $day <= $this->date("{$year}-03-05"); $day = $day->modify('+1 day')) {
                $todays[] = CalendarDate::fromString($day->format('Y-m-d'));
            }
        }

        foreach (['2026-06-15', '2026-06-16', '2100-02-28', '2100-03-01'] as $date) {
            $todays[] = CalendarDate::fromString($date);
        }

        return $todays;
    }

    /**
     * One active and one inactive employee for every joining date within WINDOW_DAYS of each cutoff.
     *
     * @param  list<CalendarDate>  $todays
     * @return array<int, array{0: CalendarDate, 1: EmploymentStatus}> id => [joining date, status]
     */
    private function seedRowsAroundCutoffs(LongServiceHighlightPolicy $policy, array $todays): array
    {
        $departmentId = DepartmentModel::factory()->create()->id;
        $dates = [];

        foreach ($todays as $today) {
            $cutoff = $this->date($policy->qualifyingJoinedBefore($today)->toString());
            for ($offset = -self::WINDOW_DAYS; $offset <= self::WINDOW_DAYS; $offset++) {
                $dates[$cutoff->modify(sprintf('%+d days', $offset))->format('Y-m-d')] = true;
            }
        }

        $records = [];
        $sequence = 0;
        foreach (array_keys($dates) as $date) {
            foreach ([EmploymentStatus::Active, EmploymentStatus::Inactive] as $status) {
                $sequence++;
                $records[] = [
                    'employee_code' => sprintf('EQ-%05d', $sequence),
                    'first_name' => 'Eq',
                    'last_name' => 'Row',
                    'email' => sprintf('eq%05d@example.com', $sequence),
                    'designation' => 'Tester',
                    'department_id' => $departmentId,
                    'joining_date' => $date,
                    'status' => $status->value,
                    'created_at' => '2026-01-01 00:00:00',
                    'updated_at' => '2026-01-01 00:00:00',
                ];
            }
        }

        foreach (array_chunk($records, 500) as $chunk) {
            DB::table('employees')->insert($chunk);
        }

        $rows = [];
        foreach (DB::table('employees')->orderBy('id')->get(['id', 'joining_date', 'status']) as $row) {
            $rows[(int) $row->id] = [CalendarDate::fromString((string) $row->joining_date), EmploymentStatus::from((string) $row->status)];
        }

        return $rows;
    }

    /**
     * @return list<int>
     */
    private function ids(EmployeeRepository $repository, HighlightFilter $filter): array
    {
        $ids = [];
        $page = 1;

        do {
            $result = $repository->paginate(new EmployeeCriteria(highlight: $filter, sort: EmployeeSort::CreatedAt), new PageRequest($page, 5_000));
            array_push($ids, ...array_map(fn (Employee $e) => (int) $e->id(), $result->items));
            $page++;
        } while ($page <= $result->lastPage());

        sort($ids);

        return $ids;
    }

    private function date(string $ymd): DateTimeImmutable
    {
        return new DateTimeImmutable($ymd.' 00:00:00', new DateTimeZone('UTC'));
    }
}
