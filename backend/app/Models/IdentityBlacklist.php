<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;

class IdentityBlacklist extends Model
{
    use HasUuids;

    protected $fillable = [
        'identifier_type',
        'identifier_hash',
        'reason',
        'offending_user_id',
        'banned_by',
    ];
}
