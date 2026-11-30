<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;

class MfaLoginChallenge extends Model
{
    use HasUuids;

    protected $table = 'mfa_login_challenges';

    protected $fillable = [
        'user_id',
        'client_id',
        'token_hash',
        'auth_method',
        'device_id',
        'device_name',
        'platform',
        'ip_address',
        'user_agent',
        'attempts',
        'expires_at',
        'consumed_at',
    ];

    protected $hidden = [
        'token_hash',
    ];

    protected $casts = [
        'attempts' => 'integer',
        'expires_at' => 'datetime',
        'consumed_at' => 'datetime',
    ];

    public function user()
    {
        return $this->belongsTo(User::class);
    }
}
