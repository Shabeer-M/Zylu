<?php

declare(strict_types=1);

namespace App\Domain\Department\ValueObjects;

use App\Domain\Department\Enums\DepartmentSort;
use App\Domain\Shared\Search\SearchTerm;

final class DepartmentCriteria
{
    public readonly ?SearchTerm $search;

    public function __construct(
        ?string $search = null,
        public readonly DepartmentSort $sort = DepartmentSort::Name,
    ) {
        $this->search = SearchTerm::fromNullable($search);
    }
}
