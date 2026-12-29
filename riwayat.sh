#!/usr/bin/env bash
# Fitur Riwayat Pendaftaran Poli (Pasien). Jalankan dari root project Laravel.
set -e
[ -f artisan ] || { echo "Jalankan dari root project (folder yang ada file artisan)"; exit 1; }

mkdir -p app/Http/Controllers/Pasien resources/views/pasien/riwayat

# ================= CONTROLLER =================
cat > app/Http/Controllers/Pasien/RiwayatPoliController.php <<'EOF'
<?php

namespace App\Http\Controllers\Pasien;

use App\Http\Controllers\Controller;
use App\Models\DaftarPoli;
use Illuminate\Support\Facades\Auth;

class RiwayatPoliController extends Controller
{
    /**
     * Semua pendaftaran poli milik pasien yang login, terbaru di atas.
     */
    public function index()
    {
        $riwayats = DaftarPoli::with(['jadwalPeriksa.dokter.poli', 'periksas'])
            ->where('id_pasien', Auth::id())
            ->latest()
            ->get();

        return view('pasien.riwayat.index', compact('riwayats'));
    }

    /**
     * Detail pemeriksaan: catatan dokter, daftar obat, total biaya.
     * Di-filter id_pasien supaya pasien tidak bisa membuka riwayat orang lain lewat URL.
     */
    public function show($id)
    {
        $daftar = DaftarPoli::with([
            'jadwalPeriksa.dokter.poli',
            'periksas.detailPeriksas.obat',
        ])
            ->where('id_pasien', Auth::id())
            ->findOrFail($id);

        $periksa = $daftar->periksas->first();

        // Belum diperiksa -> tidak ada detail yang bisa ditampilkan
        if (! $periksa) {
            return redirect()
                ->route('pasien.riwayat.index')
                ->with('message', 'Pendaftaran ini belum diperiksa dokter.')
                ->with('type', 'error');
        }

        $totalObat = $periksa->detailPeriksas->sum(fn ($detail) => $detail->obat->harga ?? 0);
        $jasaDokter = $periksa->biaya_periksa - $totalObat;

        return view('pasien.riwayat.show', compact('daftar', 'periksa', 'totalObat', 'jasaDokter'));
    }
}
EOF

# ================= VIEW: INDEX =================
cat > resources/views/pasien/riwayat/index.blade.php <<'EOF'
<x-layouts.app title="Riwayat Poli">

    {{-- Header --}}
    <div class="flex items-center justify-between mb-6">
        <h2 class="text-2xl font-bold text-slate-800">
            Riwayat Pendaftaran Poli
        </h2>
    </div>

    {{-- Card --}}
    <div class="card bg-base-100 shadow-md rounded-2 border">
        <div class="card-body p-0">

            <div class="overflow-x-auto">
                <table class="table table-zebra w-full">

                    <thead class="bg-slate-100 text-slate-500 text-xs uppercase tracking-wider">
                        <tr>
                            <th class="px-6 py-4">No</th>
                            <th class="px-6 py-4">Poli</th>
                            <th class="px-6 py-4">Dokter</th>
                            <th class="px-6 py-4">Jadwal</th>
                            <th class="px-6 py-4">Tanggal Daftar</th>
                            <th class="px-6 py-4">No Antrian</th>
                            <th class="px-6 py-4">Status</th>
                            <th class="px-6 py-4 text-right">Aksi</th>
                        </tr>
                    </thead>

                    <tbody>
                        @forelse($riwayats as $riwayat)
                        @php
                            $jadwal = $riwayat->jadwalPeriksa;
                            $sudahDiperiksa = $riwayat->periksas->isNotEmpty();
                        @endphp
                        <tr class="hover:bg-slate-50 transition">

                            <td class="px-6 py-4 text-slate-500">{{ $loop->iteration }}</td>

                            <td class="px-6 py-4 font-semibold text-slate-800">
                                {{ $jadwal?->dokter?->poli?->nama_poli ?? '-' }}
                            </td>

                            <td class="px-6 py-4 text-slate-600">
                                {{ $jadwal?->dokter?->nama ?? '-' }}
                            </td>

                            <td class="px-6 py-4 text-slate-500">
                                @if($jadwal)
                                    {{ $jadwal->hari }},
                                    {{ \Carbon\Carbon::parse($jadwal->jam_mulai)->format('H:i') }}
                                    - {{ \Carbon\Carbon::parse($jadwal->jam_selesai)->format('H:i') }}
                                @else
                                    -
                                @endif
                            </td>

                            <td class="px-6 py-4 text-slate-500">
                                {{ $riwayat->created_at?->format('d/m/Y') }}
                            </td>

                            <td class="px-6 py-4 text-slate-500">
                                {{ $riwayat->no_antrian }}
                            </td>

                            <td class="px-6 py-4">
                                @if($sudahDiperiksa)
                                    <span class="badge bg-green-100 text-green-700 border-none font-semibold">Sudah Diperiksa</span>
                                @else
                                    <span class="badge bg-amber-100 text-amber-700 border-none font-semibold">Menunggu</span>
                                @endif
                            </td>

                            <td class="px-6 py-4 text-right">
                                @if($sudahDiperiksa)
                                    <a href="{{ route('pasien.riwayat.show', $riwayat->id) }}"
                                        class="btn btn-sm bg-blue-500 hover:bg-blue-600 text-white border-none rounded-lg px-4">
                                        <i class="fas fa-eye"></i>
                                        Detail
                                    </a>
                                @else
                                    <span class="text-slate-400 text-sm">-</span>
                                @endif
                            </td>

                        </tr>
                        @empty
                        <tr>
                            <td colspan="8" class="text-center py-14 text-slate-400">
                                <div class="flex flex-col items-center justify-center gap-2">
                                    <i class="fas fa-inbox text-3xl"></i>
                                    <span>Belum ada riwayat pendaftaran poli</span>
                                </div>
                            </td>
                        </tr>
                        @endforelse
                    </tbody>

                </table>
            </div>

        </div>
    </div>

</x-layouts.app>
EOF

# ================= VIEW: SHOW =================
cat > resources/views/pasien/riwayat/show.blade.php <<'EOF'
<x-layouts.app title="Detail Riwayat Poli">

    {{-- Header --}}
    <div class="flex items-center gap-3 mb-6">
        <a href="{{ route('pasien.riwayat.index') }}" class="inline-flex items-center justify-center w-9 h-9
                  rounded-lg bg-slate-100 text-slate-500
                  hover:bg-slate-200 transition">
            <i class="fas fa-arrow-left text-sm"></i>
        </a>
        <h2 class="text-2xl font-bold text-slate-800">
            Detail Pemeriksaan
        </h2>
    </div>

    @php $jadwal = $daftar->jadwalPeriksa; @endphp

    <div class="w-full flex flex-col gap-5">

        {{-- Informasi Pendaftaran --}}
        <div class="card bg-base-100 shadow-sm rounded-2xl border border-slate-200">
            <div class="card-body p-0">
                <div class="px-6 py-4 border-b border-slate-200">
                    <h3 class="font-bold text-slate-800">Informasi Pendaftaran</h3>
                </div>
                <div class="px-6 py-5 flex flex-col gap-3 text-sm">
                    <div class="flex gap-2">
                        <span class="w-36 text-slate-500 font-medium">Poli</span>
                        <span class="text-slate-800 font-semibold">{{ $jadwal?->dokter?->poli?->nama_poli ?? '-' }}</span>
                    </div>
                    <div class="flex gap-2">
                        <span class="w-36 text-slate-500 font-medium">Dokter</span>
                        <span class="text-slate-800">{{ $jadwal?->dokter?->nama ?? '-' }}</span>
                    </div>
                    <div class="flex gap-2">
                        <span class="w-36 text-slate-500 font-medium">Jadwal</span>
                        <span class="text-slate-800">
                            @if($jadwal)
                                {{ $jadwal->hari }},
                                {{ \Carbon\Carbon::parse($jadwal->jam_mulai)->format('H:i') }}
                                - {{ \Carbon\Carbon::parse($jadwal->jam_selesai)->format('H:i') }}
                            @else
                                -
                            @endif
                        </span>
                    </div>
                    <div class="flex gap-2">
                        <span class="w-36 text-slate-500 font-medium">No. Antrian</span>
                        <span class="text-slate-800">{{ $daftar->no_antrian }}</span>
                    </div>
                    <div class="flex gap-2">
                        <span class="w-36 text-slate-500 font-medium">Keluhan</span>
                        <span class="text-slate-800">{{ $daftar->keluhan ?: '-' }}</span>
                    </div>
                    <div class="flex gap-2">
                        <span class="w-36 text-slate-500 font-medium">Tanggal Periksa</span>
                        <span class="text-slate-800">{{ \Carbon\Carbon::parse($periksa->tgl_periksa)->format('d/m/Y H:i') }}</span>
                    </div>
                </div>
            </div>
        </div>

        {{-- Catatan Dokter --}}
        <div class="card bg-base-100 shadow-sm rounded-2xl border border-slate-200">
            <div class="card-body p-0">
                <div class="px-6 py-4 border-b border-slate-200">
                    <h3 class="font-bold text-slate-800">Catatan Dokter</h3>
                </div>
                <div class="px-6 py-5 text-sm text-slate-600">
                    {{ $periksa->catatan ?: 'Tidak ada catatan' }}
                </div>
            </div>
        </div>

        {{-- Daftar Obat --}}
        <div class="card bg-base-100 shadow-sm rounded-2xl border border-slate-200">
            <div class="card-body p-0">
                <div class="px-6 py-4 border-b border-slate-200">
                    <h3 class="font-bold text-slate-800">Daftar Obat</h3>
                </div>
                @if($periksa->detailPeriksas->isNotEmpty())
                <table class="table table-zebra w-full">
                    <thead class="bg-slate-100 text-slate-500 text-xs uppercase tracking-wider">
                        <tr>
                            <th class="px-6 py-4">#</th>
                            <th class="px-6 py-4">Nama Obat</th>
                            <th class="px-6 py-4">Kemasan</th>
                            <th class="px-6 py-4 text-right">Harga</th>
                        </tr>
                    </thead>
                    <tbody>
                        @foreach($periksa->detailPeriksas as $detail)
                        <tr class="hover:bg-slate-50 transition">
                            <td class="px-6 py-4 text-slate-500">{{ $loop->iteration }}</td>
                            <td class="px-6 py-4 font-semibold text-slate-800">{{ $detail->obat->nama_obat ?? '-' }}</td>
                            <td class="px-6 py-4 text-slate-500">{{ $detail->obat->kemasan ?? '-' }}</td>
                            <td class="px-6 py-4 text-slate-500 text-right">Rp {{ number_format($detail->obat->harga ?? 0, 0, ',', '.') }}</td>
                        </tr>
                        @endforeach
                    </tbody>
                </table>
                @else
                <div class="px-6 py-5 text-sm text-slate-400">Tidak ada obat yang diresepkan</div>
                @endif
            </div>
        </div>

        {{-- Rincian Biaya --}}
        <div class="card bg-base-100 shadow-sm rounded-2xl border border-slate-200">
            <div class="card-body px-6 py-5 flex flex-col gap-3 text-sm">
                <div class="flex justify-between text-slate-600">
                    <span>Jasa Dokter</span>
                    <span>Rp {{ number_format($jasaDokter, 0, ',', '.') }}</span>
                </div>
                <div class="flex justify-between text-slate-600">
                    <span>Total Obat</span>
                    <span>Rp {{ number_format($totalObat, 0, ',', '.') }}</span>
                </div>
                <div class="flex justify-between items-center border-t border-slate-200 pt-3">
                    <span class="font-bold text-slate-700">Total Biaya</span>
                    <span class="text-2xl font-bold text-[#2d4499]">
                        Rp {{ number_format($periksa->biaya_periksa, 0, ',', '.') }}
                    </span>
                </div>
            </div>
        </div>

    </div>

</x-layouts.app>
EOF

# ================= ROUTES =================
if ! grep -q "RiwayatPoliController" routes/web.php; then
  perl -0pi -e 's/(use App\\Http\\Controllers\\Pasien\\PoliController;)/$1\nuse App\\Http\\Controllers\\Pasien\\RiwayatPoliController;/' routes/web.php
  perl -0pi -e "s/(->name\('pasien\.daftar\.submit'\);)/\$1\n\n    Route::get('\/riwayat', [RiwayatPoliController::class, 'index'])->name('pasien.riwayat.index');\n    Route::get('\/riwayat\/{id}', [RiwayatPoliController::class, 'show'])->name('pasien.riwayat.show');/" routes/web.php
fi

# ================= SIDEBAR =================
SIDEBAR=resources/views/components/partials/sidebar.blade.php
if ! grep -q "pasien.riwayat.index" "$SIDEBAR"; then
  perl -0pi -e 's/(    Pendaftaran Periksa\n<\/a>)/$1\n            <a href="{{ route(\x27pasien.riwayat.index\x27) }}"\n                class="{{ \$baseLink }} {{ request()->routeIs(\x27pasien.riwayat.*\x27) ? \$active : \$inactive }}">\n                <i class="fas fa-clock-rotate-left w-4 text-center"><\/i>\n                Riwayat Poli\n            <\/a>/' "$SIDEBAR"
fi

php artisan optimize:clear >/dev/null 2>&1 || true
grep -q "RiwayatPoliController" routes/web.php && echo "OK route" || echo "GAGAL route: tambahkan manual"
grep -q "pasien.riwayat.index" "$SIDEBAR" && echo "OK sidebar" || echo "GAGAL sidebar: tambahkan manual"
echo "Selesai. Buka /pasien/riwayat"
