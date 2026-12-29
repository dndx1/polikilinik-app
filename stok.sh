#!/usr/bin/env bash
# Fitur Stok Obat: input stok, stok berkurang saat resep, tolak jika habis.
# Sekalian: perbaiki halaman Edit Obat & keamanan simpan periksa. Jalankan dari root project.
set -e
[ -f artisan ] || { echo "Jalankan dari root project (folder yang ada file artisan)"; exit 1; }

# ================= 0. PASTIKAN KOLOM STOK ADA (kalau export.sh belum dijalankan) =================
if ! ls database/migrations/*_add_stok_to_obat_table.php >/dev/null 2>&1; then
cat > "database/migrations/$(date +%Y_%m_%d_%H%M%S)_add_stok_to_obat_table.php" <<'EOF'
<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('obat', function (Blueprint $table) {
            $table->integer('stok')->default(0)->after('harga');
        });
    }

    public function down(): void
    {
        Schema::table('obat', function (Blueprint $table) {
            $table->dropColumn('stok');
        });
    }
};
EOF
fi
grep -q "'stok'" app/Models/Obat.php || perl -0pi -e "s/('harga',)/\$1\n        'stok',/" app/Models/Obat.php

# ================= 1. OBAT CONTROLLER =================
cat > app/Http/Controllers/Admin/ObatController.php <<'EOF'
<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\Obat;
use Illuminate\Http\Request;

class ObatController extends Controller
{
    public function index()
    {
        $obats = Obat::orderBy('nama_obat')->get();
        return view('admin.obat.index', compact('obats'));
    }

    public function create()
    {
        return view('admin.obat.create');
    }

    private function validateObat(Request $request): array
    {
        return $request->validate([
            'nama_obat' => 'required|string|max:255',
            'kemasan' => 'nullable|string|max:35',
            'harga' => 'required|integer|min:0',
            'stok' => 'required|integer|min:0',
        ]);
    }

    public function store(Request $request)
    {
        Obat::create($this->validateObat($request));

        return redirect()
            ->route('obat.index')
            ->with('success', 'Data obat berhasil ditambahkan.');
    }

    public function edit(string $id)
    {
        $obat = Obat::findOrFail($id);
        return view('admin.obat.edit', compact('obat'));
    }

    public function update(Request $request, string $id)
    {
        $obat = Obat::findOrFail($id);
        $obat->update($this->validateObat($request));

        return redirect()
            ->route('obat.index')
            ->with('success', 'Data obat berhasil diperbarui.');
    }

    public function destroy(string $id)
    {
        $obat = Obat::findOrFail($id);

        // Obat yang sudah pernah diresepkan tidak boleh dihapus,
        // supaya riwayat resep pasien tidak ikut hilang (detail_periksa cascade).
        if ($obat->detailPeriksas()->exists()) {
            return redirect()
                ->route('obat.index')
                ->with('error', "Obat {$obat->nama_obat} sudah pernah diresepkan, tidak bisa dihapus.");
        }

        $obat->delete();

        return redirect()
            ->route('obat.index')
            ->with('success', 'Data obat berhasil dihapus.');
    }
}
EOF

# ================= 2. FORM OBAT (create & edit pakai satu partial) =================
cat > resources/views/admin/obat/_form.blade.php <<'EOF'
{{-- Dipakai create & edit. $obat = null saat create. --}}
<div class="grid grid-cols-1 md:grid-cols-2 gap-6 mb-6">

    {{-- Nama Obat --}}
    <div>
        <label class="block text-sm font-semibold text-slate-700 mb-1">
            Nama Obat <span class="text-red-500">*</span>
        </label>
        <input type="text" name="nama_obat" value="{{ old('nama_obat', $obat->nama_obat ?? '') }}"
            placeholder="Masukkan nama obat..." class="w-full px-4 py-2 border-2 rounded-lg p-2
                      focus:border-primary focus:outline-none
                      @error('nama_obat') border-red-500 @enderror" required>
        @error('nama_obat')
        <p class="text-xs text-red-500 mt-1">{{ $message }}</p>
        @enderror
    </div>

    {{-- Kemasan --}}
    <div>
        <label class="block text-sm font-semibold text-slate-700 mb-1">
            Kemasan
        </label>
        <input type="text" name="kemasan" value="{{ old('kemasan', $obat->kemasan ?? '') }}"
            placeholder="Contoh: Strip, Botol, Tube..." class="w-full px-4 py-2 border-2 rounded-lg p-2
                      focus:border-primary focus:outline-none
                      @error('kemasan') border-red-500 @enderror">
        @error('kemasan')
        <p class="text-xs text-red-500 mt-1">{{ $message }}</p>
        @enderror
    </div>

    {{-- Harga --}}
    <div>
        <label class="block text-sm font-semibold text-slate-700 mb-1">
            Harga <span class="text-red-500">*</span>
        </label>
        <div class="flex items-center border-2 rounded-lg px-4 py-2 focus-within:border-primary
                    @error('harga') border-red-500 @enderror">
            <span class="text-slate-500 text-sm font-semibold mr-2">Rp</span>
            <input type="number" name="harga" value="{{ old('harga', $obat->harga ?? '') }}"
                placeholder="0" min="0" step="1" class="w-full focus:outline-none" required>
        </div>
        @error('harga')
        <p class="text-xs text-red-500 mt-1">{{ $message }}</p>
        @enderror
    </div>

    {{-- Stok --}}
    <div>
        <label class="block text-sm font-semibold text-slate-700 mb-1">
            Stok <span class="text-red-500">*</span>
        </label>
        <input type="number" name="stok" value="{{ old('stok', $obat->stok ?? 0) }}"
            placeholder="0" min="0" step="1" class="w-full px-4 py-2 border-2 rounded-lg p-2
                      focus:border-primary focus:outline-none
                      @error('stok') border-red-500 @enderror" required>
        @error('stok')
        <p class="text-xs text-red-500 mt-1">{{ $message }}</p>
        @enderror
    </div>

</div>

{{-- Buttons --}}
<div class="flex gap-3 mt-8">
    <button type="submit" class="px-6 py-2.5 rounded-xl bg-primary
               hover:bg-primary/90 text-white
               font-semibold text-sm transition">
        <i class="fas fa-save mr-1"></i>
        Simpan
    </button>

    <a href="{{ route('obat.index') }}" class="px-6 py-2.5 rounded-xl bg-slate-100
              hover:bg-slate-200 text-slate-600
              font-semibold text-sm transition">
        Batal
    </a>
</div>
EOF

for mode in create edit; do
  if [ "$mode" = create ]; then TITLE="Tambah Obat"; ACTION="route('obat.store')"; METHOD=""; PASS="['obat' => null]";
  else TITLE="Edit Obat"; ACTION="route('obat.update', \$obat->id)"; METHOD="                @method('PUT')"; PASS="['obat' => \$obat]"; fi
cat > resources/views/admin/obat/$mode.blade.php <<EOF
<x-layouts.app title="$TITLE">

    {{-- Header --}}
    <div class="flex items-center gap-3 mb-6">
        <a href="{{ route('obat.index') }}" class="flex items-center justify-center w-9 h-9
                  rounded-lg bg-slate-100 hover:bg-slate-200
                  text-slate-600 transition">
            <i class="fas fa-arrow-left text-sm"></i>
        </a>

        <h2 class="text-2xl font-bold text-slate-800">
            $TITLE
        </h2>
    </div>

    {{-- Card --}}
    <div class="card bg-base-100 shadow-md rounded-2xl border border-slate-200">
        <div class="card-body p-8">

            <form action="{{ $ACTION }}" method="POST">
                @csrf
$METHOD
                @include('admin.obat._form', $PASS)
            </form>

        </div>
    </div>

</x-layouts.app>
EOF
done

# ================= 3. KOLOM STOK DI TABEL OBAT =================
IDX=resources/views/admin/obat/index.blade.php
if ! grep -q "obat->stok" $IDX; then
  perl -0pi -e 's/(<th class="px-6 py-4">Harga<\/th>)/$1\n                            <th class="px-6 py-4">Stok<\/th>/' $IDX
  perl -0pi -e 's/(Rp \{\{ number_format\(\$obat->harga, 0, \x27,\x27, \x27.\x27\) \}\}\s*<\/td>)/$1\n\n                            <td class="px-6 py-4">\n                                \@if(\$obat->stok < 1)\n                                <span class="inline-block px-3 py-1 text-xs font-semibold rounded-full bg-red-100 text-red-600">Habis<\/span>\n                                \@elseif(\$obat->stok <= 10)\n                                <span class="inline-block px-3 py-1 text-xs font-semibold rounded-full bg-amber-100 text-amber-700">{{ \$obat->stok }} (menipis)<\/span>\n                                \@else\n                                <span class="font-semibold text-slate-800">{{ \$obat->stok }}<\/span>\n                                \@endif\n                            <\/td>/' $IDX
  perl -0pi -e 's/colspan="4"/colspan="5"/' $IDX
fi

# ================= 4. PERIKSA PASIEN: stok berkurang, tolak kalau habis, biaya dihitung server =================
cat > app/Http/Controllers/Dokter/PeriksaPasienController.php <<'EOF'
<?php

namespace App\Http\Controllers\Dokter;

use App\Http\Controllers\Controller;
use App\Models\DaftarPoli;
use App\Models\DetailPeriksa;
use App\Models\Obat;
use App\Models\Periksa;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;

class PeriksaPasienController extends Controller
{
    private const JASA_DOKTER = 150000;

    public function index()
    {
        $dokterId = Auth::id();

        $daftarPasien = DaftarPoli::with(['pasien', 'jadwalPeriksa', 'periksas'])
            ->whereHas('jadwalPeriksa', function ($query) use ($dokterId) {
                $query->where('id_dokter', $dokterId);
            })
            ->orderBy('no_antrian')
            ->get();

        return view('dokter.periksa-pasien.index', compact('daftarPasien'));
    }

    /**
     * Pendaftaran hanya boleh diakses dokter pemilik jadwalnya.
     */
    private function findDaftarMilikDokter($id): DaftarPoli
    {
        return DaftarPoli::whereHas('jadwalPeriksa', function ($query) {
            $query->where('id_dokter', Auth::id());
        })->findOrFail($id);
    }

    public function create($id)
    {
        $daftar = $this->findDaftarMilikDokter($id);

        if ($daftar->periksas()->exists()) {
            return redirect()
                ->route('periksa-pasien.index')
                ->with('error', 'Pasien ini sudah diperiksa.');
        }

        $obats = Obat::orderBy('nama_obat')->get();
        return view('dokter.periksa-pasien.create', compact('obats', 'id'));
    }

    public function store(Request $request)
    {
        $request->validate([
            'id_daftar_poli' => 'required|exists:daftar_poli,id',
            'obat_json' => 'required',
            'catatan' => 'nullable|string',
        ]);

        $daftar = $this->findDaftarMilikDokter($request->id_daftar_poli);

        if ($daftar->periksas()->exists()) {
            return redirect()
                ->route('periksa-pasien.index')
                ->with('error', 'Pasien ini sudah diperiksa.');
        }

        $obatIds = json_decode($request->obat_json, true);
        $obatIds = is_array($obatIds) ? array_values(array_unique(array_map('intval', $obatIds))) : [];

        try {
            // Semua langkah dalam satu transaksi: kalau satu gagal, semuanya dibatalkan.
            DB::transaction(function () use ($request, $obatIds) {
                // lockForUpdate: kunci baris obat supaya dua dokter tidak mengambil stok terakhir bersamaan
                $obats = Obat::whereIn('id', $obatIds)->lockForUpdate()->get();

                if ($obats->count() !== count($obatIds)) {
                    throw new \RuntimeException('Ada obat yang tidak ditemukan.');
                }

                $habis = $obats->filter(fn ($obat) => $obat->stok < 1);
                if ($habis->isNotEmpty()) {
                    throw new \RuntimeException('Stok obat habis: ' . $habis->pluck('nama_obat')->join(', '));
                }

                // Biaya dihitung ulang di server dari harga di database, bukan dari input form
                $periksa = Periksa::create([
                    'id_daftar_poli' => $request->id_daftar_poli,
                    'tgl_periksa' => now(),
                    'catatan' => $request->catatan,
                    'biaya_periksa' => self::JASA_DOKTER + $obats->sum('harga'),
                ]);

                foreach ($obats as $obat) {
                    DetailPeriksa::create([
                        'id_periksa' => $periksa->id,
                        'id_obat' => $obat->id,
                    ]);

                    $obat->decrement('stok');
                }
            });
        } catch (\RuntimeException $e) {
            return back()->withInput()->with('error', $e->getMessage());
        }

        return redirect()
            ->route('periksa-pasien.index')
            ->with('success', 'Data periksa berhasil disimpan.');
    }
}
EOF

# Dropdown obat: tampilkan stok, obat habis tidak bisa dipilih
PC=resources/views/dokter/periksa-pasien/create.blade.php
if ! grep -q "obat->stok" $PC; then
  perl -0pi -e 's/data-harga="\{\{ \$obat->harga \}\}">/data-harga="{{ \$obat->harga }}" {{ \$obat->stok < 1 ? \x27disabled\x27 : \x27\x27 }}>/' $PC
  perl -0pi -e 's/(\{\{ \$obat->nama_obat \}\} - Rp\{\{ number_format\(\$obat->harga\) \}\})/$1 (stok: {{ \$obat->stok }})/' $PC
fi

# ================= 5. FIX: pesan di riwayat pasien pakai key yang ditampilkan layout =================
RP=app/Http/Controllers/Pasien/RiwayatPoliController.php
[ -f $RP ] && perl -0pi -e "s/->with\('message', 'Pendaftaran ini belum diperiksa dokter\.'\)\s*->with\('type', 'error'\)/->with('error', 'Pendaftaran ini belum diperiksa dokter.')/" $RP

# ================= 6. MIGRATE & CEK =================
php artisan migrate
php artisan optimize:clear >/dev/null 2>&1 || true
grep -q "obat->stok" $IDX && echo "OK kolom stok di tabel obat" || echo "GAGAL kolom stok tabel: tambahkan manual"
grep -q "obat->stok" $PC && echo "OK stok di dropdown periksa" || echo "GAGAL dropdown periksa: tambahkan manual"
echo "Selesai."
