<?php

declare(strict_types=1);

namespace App\Infrastructure\Persistence\Support;

use App\Domain\Shared\Search\SearchTerm;

/**
 * Builds a "contains" LIKE pattern for use with `ESCAPE '!'` (API_SPECIFICATION §5.2.1).
 * `!`, `%` and `_` in the user's term match only themselves. An explicit escape character is
 * used instead of MySQL's default backslash, whose behaviour depends on NO_BACKSLASH_ESCAPES.
 */
final class LikePattern
{
    public const ESCAPE_CLAUSE = "ESCAPE '!'";

    public static function contains(SearchTerm $term): string
    {
        return '%'.strtr($term->value, ['!' => '!!', '%' => '!%', '_' => '!_']).'%';
    }
}
