<?php

declare(strict_types=1);

namespace App\Http\Resources\Api\V1;

use App\Domain\Shared\Pagination\PaginatedResult;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * The paginated collection envelope (API_SPECIFICATION §2): data, meta.pagination (+ extra meta)
 * and links that preserve the active query parameters.
 */
final class PaginatedResponse
{
    /**
     * @template T
     *
     * @param  PaginatedResult<T>  $result
     * @param  callable(T): JsonResource  $toResource
     * @param  array<string, mixed>  $extraMeta
     */
    public static function make(PaginatedResult $result, callable $toResource, Request $request, array $extraMeta = []): JsonResponse
    {
        $last = $result->lastPage();
        $current = $result->page->page;

        return new JsonResponse([
            'data' => array_map(fn ($item) => $toResource($item)->toArray($request), $result->items),
            'meta' => [
                'pagination' => [
                    'current_page' => $current,
                    'per_page' => $result->page->perPage,
                    'total' => $result->total,
                    'last_page' => $last,
                    'from' => $result->from(),
                    'to' => $result->to(),
                ],
                ...$extraMeta,
            ],
            'links' => [
                'first' => self::pageUrl($request, 1, $result->page->perPage),
                'last' => self::pageUrl($request, $last, $result->page->perPage),
                'prev' => $current > 1 ? self::pageUrl($request, min($current - 1, $last), $result->page->perPage) : null,
                'next' => $current < $last ? self::pageUrl($request, $current + 1, $result->page->perPage) : null,
            ],
        ]);
    }

    private static function pageUrl(Request $request, int $page, int $perPage): string
    {
        $query = array_merge($request->query(), ['page' => $page, 'per_page' => $perPage]);

        return $request->url().'?'.http_build_query($query);
    }
}
