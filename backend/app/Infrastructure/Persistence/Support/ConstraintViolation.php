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

    /**
     * Whether a unique-key violation was raised by the named index (e.g. employees_email_unique).
     *
     * Only the driver's own message is read (the previous exception, or an empty string when
     * there is none): QueryException::getMessage() embeds the SQL with its bound values, which
     * user input controls. Within the driver message, only the trailing
     * "for key '<table>.<index>'" clause is compared, so a duplicated value echoed in
     * "Duplicate entry '...'" cannot match either.
     */
    public static function violatesIndex(QueryException $exception, string $indexName): bool
    {
        $driverMessage = $exception->getPrevious()?->getMessage() ?? '';

        if (preg_match("/for key '([^']*)'\\s*\$/", $driverMessage, $matches) !== 1) {
            return false;
        }

        $key = $matches[1];
        $separator = strrpos($key, '.');

        return ($separator === false ? $key : substr($key, $separator + 1)) === $indexName;
    }

    private static function driverCode(QueryException $exception): ?int
    {
        $code = $exception->errorInfo[1] ?? null;

        return is_numeric($code) ? (int) $code : null;
    }
}
