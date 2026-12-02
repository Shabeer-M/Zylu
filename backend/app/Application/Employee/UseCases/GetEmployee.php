<?php

declare(strict_types=1);

namespace App\Application\Employee\UseCases;

use App\Application\Employee\DTOs\LongServiceStatus;
use App\Domain\Employee\Exceptions\EmployeeNotFound;
use App\Domain\Employee\Repositories\EmployeeRepository;

final class GetEmployee
{
    public function __construct(
        private readonly EmployeeRepository $employees,
        private readonly AssessLongServiceStatus $assess,
    ) {}

    /**
     * @throws EmployeeNotFound
     */
    public function execute(int $id): LongServiceStatus
    {
        return $this->assess->execute($this->employees->findById($id) ?? throw new EmployeeNotFound($id))[0];
    }
}
