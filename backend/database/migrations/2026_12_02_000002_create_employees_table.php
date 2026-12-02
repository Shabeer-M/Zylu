<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * docs/DATABASE_DESIGN.md §2.2-§4 and ADR-004.
 *
 * - joining_date is DATE (date-only; no timezone can shift it).
 * - status values are listed literally so this migration stays a frozen snapshot of the schema.
 * - years_of_service / is_highlighted are never stored (BR-7).
 * - Deleting a department that still has employees is refused (RESTRICT); id changes cascade.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('employees', function (Blueprint $table) {
            $table->id();
            $table->string('employee_code', 20)->unique();
            $table->string('first_name', 100);
            $table->string('last_name', 100);
            $table->string('email', 255)->unique();
            $table->string('phone', 20)->nullable();
            $table->string('designation', 100);
            $table->foreignId('department_id')
                ->constrained('departments')
                ->restrictOnDelete()
                ->cascadeOnUpdate();
            $table->date('joining_date');
            $table->enum('status', ['active', 'inactive'])->default('active');
            $table->timestamps();

            $table->index(['status', 'joining_date'], 'employees_status_joining_date_index');
            $table->index('joining_date', 'employees_joining_date_index');
            $table->index(['last_name', 'first_name'], 'employees_last_name_first_name_index');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('employees');
    }
};
