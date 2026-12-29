#!/usr/bin/env bash
# Fitur Profil & Ganti Password untuk semua role (admin, dokter, pasien). Jalankan dari root project.
set -e
[ -f artisan ] || { echo "Jalankan dari root project (folder yang ada file artisan)"; exit 1; }

mkdir -p resources/views/profile

# ================= 1. CONTROLLER =================
cat > app/Http/Controllers/ProfileController.php <<'EOF'
<?php

namespace App\Http\Controllers;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Hash;

class ProfileController extends Controller
{
    public function edit()
    {
        return view('profile.edit', ['user' => Auth::user()]);
    }

    public function updatePassword(Request $request)
    {
        $request->validate([
            // current_password: bawaan Laravel, cek ke hash password user yang login
            'current_password' => ['required', 'current_password'],
            // confirmed: wajib sama dengan field password_confirmation
            'password' => ['required', 'string', 'min:8', 'confirmed', 'different:current_password'],
        ], [
            'current_password.required' => 'Password lama wajib diisi.',
            'current_password.current_password' => 'Password lama salah.',
            'password.required' => 'Password baru wajib diisi.',
            'password.min' => 'Password baru minimal 8 karakter.',
            'password.confirmed' => 'Konfirmasi password baru tidak cocok.',
            'password.different' => 'Password baru harus berbeda dari password lama.',
        ]);

        $user = Auth::user();
        $user->password = Hash::make($request->password);
        $user->save();

        return back()->with('success', 'Password berhasil diganti.');
    }
}
EOF

# ================= 2. VIEW =================
cat > resources/views/profile/edit.blade.php <<'EOF'
<x-layouts.app title="Profil">

    <div class="flex items-center justify-between mb-6">
        <h2 class="text-2xl font-bold text-slate-800">Profil</h2>
    </div>

    <div class="grid grid-cols-1 lg:grid-cols-3 gap-5">

        {{-- Info Akun --}}
        <div class="card bg-base-100 shadow-sm rounded-2xl border border-slate-200">
            <div class="card-body p-6 flex flex-col items-center text-center gap-2">
                <div class="w-16 h-16 rounded-full bg-primary text-white flex items-center justify-center text-2xl font-bold">
                    {{ strtoupper(substr($user->nama ?? 'U', 0, 1)) }}
                </div>
                <div class="font-bold text-slate-800 text-lg">{{ $user->nama }}</div>
                <div class="text-sm text-slate-500">{{ $user->email }}</div>
                <span class="mt-1 px-3 py-1 text-xs font-semibold uppercase tracking-wider rounded-full bg-indigo-100 text-indigo-600">
                    {{ $user->role }}
                </span>
            </div>
        </div>

        {{-- Ganti Password --}}
        <div class="card bg-base-100 shadow-sm rounded-2xl border border-slate-200 lg:col-span-2">
            <div class="card-body p-0">
                <div class="px-6 py-4 border-b border-slate-200">
                    <h3 class="font-bold text-slate-800">Ganti Password</h3>
                </div>

                <form action="{{ route($user->role . '.profile.password') }}" method="POST" class="px-6 py-6 flex flex-col gap-5">
                    @csrf
                    @method('PUT')

                    @foreach ([
                        'current_password' => 'Password Lama',
                        'password' => 'Password Baru',
                        'password_confirmation' => 'Konfirmasi Password Baru',
                    ] as $field => $label)
                    <div>
                        <label for="{{ $field }}" class="block text-sm font-semibold text-slate-700 mb-1">
                            {{ $label }} <span class="text-red-500">*</span>
                        </label>
                        <div class="relative">
                            <input type="password" id="{{ $field }}" name="{{ $field }}" autocomplete="{{ $field === 'current_password' ? 'current-password' : 'new-password' }}"
                                class="w-full px-4 py-2 pr-11 border-2 rounded-lg focus:border-primary focus:outline-none
                                       @error($field) border-red-500 @enderror">
                            <button type="button" onclick="togglePassword('{{ $field }}', this)"
                                class="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-slate-600">
                                <i class="fas fa-eye"></i>
                            </button>
                        </div>
                        @error($field)
                        <p class="text-xs text-red-500 mt-1">{{ $message }}</p>
                        @enderror
                    </div>
                    @endforeach

                    <div>
                        <button type="submit" class="px-6 py-2.5 rounded-xl bg-primary hover:bg-primary/90 text-white font-semibold text-sm transition">
                            <i class="fas fa-key mr-1"></i>
                            Simpan Password
                        </button>
                    </div>
                </form>
            </div>
        </div>

    </div>

    <script>
        function togglePassword(id, btn) {
            const input = document.getElementById(id);
            const icon = btn.querySelector('i');
            const show = input.type === 'password';
            input.type = show ? 'text' : 'password';
            icon.classList.toggle('fa-eye', !show);
            icon.classList.toggle('fa-eye-slash', show);
        }
    </script>

</x-layouts.app>
EOF

# ================= 3. ROUTES: satu set per role, supaya sidebar tiap role tetap tampil =================
if ! grep -q "ProfileController" routes/web.php; then
  perl -0pi -e 's/(use App\\Http\\Controllers\\AuthController;)/$1\nuse App\\Http\\Controllers\\ProfileController;/' routes/web.php
  cat >> routes/web.php <<'EOF'


// Profil & ganti password: bisa diakses semua role
foreach (['admin', 'dokter', 'pasien'] as $role) {
    Route::middleware(['auth', "role:$role"])->prefix($role)->name("$role.")->group(function () {
        Route::get('/profile', [ProfileController::class, 'edit'])->name('profile');
        Route::put('/profile/password', [ProfileController::class, 'updatePassword'])->name('profile.password');
    });
}
EOF
fi

# ================= 4. SIDEBAR: menu Profil di atas tombol Keluar (semua role) =================
SB=resources/views/components/partials/sidebar.blade.php
if ! grep -q "\.profile'" $SB; then
  perl -0pi -e 's/(<div class="p-4 border-t border-white\/10">)/$1\n        <a href="{{ route(auth()->user()->role . \x27.profile\x27) }}"\n            class="mb-3 w-full flex items-center justify-center gap-2 px-4 py-2.5 rounded-lg text-sm font-semibold transition-all\n                   {{ request()->routeIs(\x27*.profile\x27) ? \x27bg-white\/20 text-white\x27 : \x27text-slate-300 hover:bg-white\/10 hover:text-white\x27 }}">\n            <i class="fas fa-user-gear w-4"><\/i>\n            Profil\n        <\/a>/' $SB
fi

# ================= 5. HEADER: kolom nama di tabel users adalah "nama", bukan "name" =================
perl -pi -e 's/auth\(\)->user\(\)->name \?\?/auth()->user()->nama ??/g' resources/views/components/partials/header.blade.php

php artisan optimize:clear >/dev/null 2>&1 || true
grep -q "\.profile'" $SB && echo "OK menu Profil di sidebar" || echo "GAGAL sidebar: tambahkan manual"
php artisan route:list --name=profile
echo "Selesai. Buka menu Profil di sidebar (semua role)."
