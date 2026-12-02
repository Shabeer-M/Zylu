<?php

declare(strict_types=1);

namespace App\Domain\Shared\Pagination;

/**
 * One page of items plus the total count, independent of Eloquent's paginator (ARCHITECTURE §3.2).
 *
 * @template T
 */
final class PaginatedResult
{
    /**
     * @param  list<T>  $items
     */
    public function __construct(
        public readonly array $items,
        public readonly int $total,
        public readonly PageRequest $page,
    ) {
        if ($total < 0 || count($items) > $page->perPage) {
            throw new InvalidPageRequest('A page cannot hold more items than requested or have a negative total.');
        }
    }

    public function lastPage(): int
    {
        return max(1, (int) ceil($this->total / $this->page->perPage));
    }

    /** 1-based position of the first item, or null for an empty page. */
    public function from(): ?int
    {
        return $this->items === [] ? null : $this->page->offset() + 1;
    }

    /** 1-based position of the last item, or null for an empty page. */
    public function to(): ?int
    {
        return $this->items === [] ? null : $this->page->offset() + count($this->items);
    }

    /**
     * @template U
     *
     * @param  callable(T): U  $mapper
     * @return PaginatedResult<U>
     */
    public function map(callable $mapper): self
    {
        return new self(array_map($mapper, $this->items), $this->total, $this->page);
    }
}
