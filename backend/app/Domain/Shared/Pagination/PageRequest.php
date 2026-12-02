<?php

declare(strict_types=1);

namespace App\Domain\Shared\Pagination;

/**
 * A 1-based page of a result set. Upper bounds for clients (per_page <= 100) are enforced by
 * request validation; the domain only rejects values that are meaningless or would overflow.
 */
final class PageRequest
{
    public function __construct(
        public readonly int $page = 1,
        public readonly int $perPage = 15,
    ) {
        if ($page < 1 || $perPage < 1) {
            throw new InvalidPageRequest(sprintf('Page (%d) and per-page (%d) must both be at least 1.', $page, $perPage));
        }

        if ($page - 1 > intdiv(PHP_INT_MAX, $perPage)) {
            throw new InvalidPageRequest(sprintf('Page %d with %d per page is out of range.', $page, $perPage));
        }
    }

    public function offset(): int
    {
        return ($this->page - 1) * $this->perPage;
    }
}
