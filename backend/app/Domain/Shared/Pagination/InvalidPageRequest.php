<?php

declare(strict_types=1);

namespace App\Domain\Shared\Pagination;

use InvalidArgumentException;

final class InvalidPageRequest extends InvalidArgumentException {}
