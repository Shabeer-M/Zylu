<?php

namespace Tests\Unit\Domain\Shared;

use App\Domain\Shared\Pagination\InvalidPageRequest;
use App\Domain\Shared\Pagination\PageRequest;
use App\Domain\Shared\Pagination\PaginatedResult;
use PHPUnit\Framework\Attributes\DataProvider;
use PHPUnit\Framework\Attributes\Test;
use PHPUnit\Framework\TestCase;

class PaginationTest extends TestCase
{
    #[Test]
    public function a_page_request_exposes_its_offset(): void
    {
        $this->assertSame(0, (new PageRequest(1, 15))->offset());
        $this->assertSame(30, (new PageRequest(3, 15))->offset());
        $this->assertSame(15, (new PageRequest)->perPage, 'API default per_page is 15.');
    }

    /**
     * @return array<string, array{0: int, 1: int}>
     */
    public static function invalidPageRequests(): array
    {
        return [
            'page zero' => [0, 15],
            'negative page' => [-1, 15],
            'per page zero' => [1, 0],
            'offset would overflow' => [PHP_INT_MAX, 100],
        ];
    }

    #[Test]
    #[DataProvider('invalidPageRequests')]
    public function invalid_page_requests_are_rejected(int $page, int $perPage): void
    {
        $this->expectException(InvalidPageRequest::class);

        new PageRequest($page, $perPage);
    }

    #[Test]
    public function a_paginated_result_reports_its_window(): void
    {
        $result = new PaginatedResult(['p', 'q', 'r'], 63, new PageRequest(2, 15));

        $this->assertSame(5, $result->lastPage());
        $this->assertSame(16, $result->from());
        $this->assertSame(18, $result->to());
        $this->assertSame(['P', 'Q', 'R'], $result->map(strtoupper(...))->items);
        $this->assertSame(63, $result->map(strtoupper(...))->total);
    }

    #[Test]
    public function an_empty_page_has_no_window_and_at_least_one_page(): void
    {
        $empty = new PaginatedResult([], 0, new PageRequest(1, 15));
        $beyond = new PaginatedResult([], 10, new PageRequest(9, 15));

        $this->assertSame(1, $empty->lastPage());
        $this->assertNull($empty->from());
        $this->assertNull($empty->to());
        $this->assertNull($beyond->from());
        $this->assertSame(1, $beyond->lastPage());
    }

    #[Test]
    public function a_page_cannot_hold_more_items_than_requested(): void
    {
        $this->expectException(InvalidPageRequest::class);

        new PaginatedResult(['a', 'b', 'c'], 3, new PageRequest(1, 2));
    }
}
