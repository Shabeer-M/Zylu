<?php

/*
|--------------------------------------------------------------------------
| Database seeding
|--------------------------------------------------------------------------
|
| The administrator account is provisioned only from the environment
| (docs/DATABASE_DESIGN.md §7, docs/SECURITY_DESIGN.md §4). There are no
| defaults for the email or password: AdminUserSeeder skips provisioning
| when they are absent (outside production) and refuses weak values.
|
*/

return [

    'admin' => [
        'name' => env('SEED_ADMIN_NAME', 'HR Admin'),
        'email' => env('SEED_ADMIN_EMAIL'),
        'password' => env('SEED_ADMIN_PASSWORD'),
    ],

];
