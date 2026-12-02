<?php

declare(strict_types=1);

namespace App\Infrastructure\Persistence\Support;

use Illuminate\Database\QueryException;

/**
 * Classifies MySQL integrity errors so repositories can translate them into domain exceptions.
 */
final class ConstraintViolation
{
    /** 1451: cannot delete or update a parent row - a foreign key references it. */
    private const ROW_IS_REFERENCED = 1451;

    /** 1452: cannot add or update a child row - the referenced parent does not exist. */
    private const MISSING_PARENT_ROW = 1452;

    public static function isRowReferenced(QueryException $exception): bool
    {
        return self::driverCode($exception) === self::ROW_IS_REFERENCED;
    }

    public static function isMissingParentRow(QueryException $exception): bool
    {
        return self::driverCode($exception) === self::MISSING_PARENT_ROW;
    }

    /** Whether a unique-key violation was raised by the named index (e.g. employees_email_unique). */
    public static function violatesIndex(QueryException $exception, string $indexName): bool
    {
        return str_contains($exception->getMessage(), $indexName);
    }

    private static function driverCode(QueryException $exception): ?int
    {
        $code = $exception->errorInfo[1] ?? null;

        return is_numeric($code) ? (int) $code : null;
    }
}
