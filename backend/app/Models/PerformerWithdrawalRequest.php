<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;

class PerformerWithdrawalRequest extends Model
{
    use HasUuids;

    protected $hidden = ['account_number', 'request_key', 'user_id'];
    protected $casts = ['account_number' => 'encrypted', 'amount' => 'decimal:2', 'fee' => 'decimal:2'];
}
