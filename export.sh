#!/usr/bin/env bash
# Fitur Export Excel & PDF (Dokter, Pasien, Obat) untuk Admin. Jalankan dari root project Laravel.
set -e
[ -f artisan ] || { echo "Jalankan dari root project (folder yang ada file artisan)"; exit 1; }

# ================= 1. PACKAGE =================
if ! grep -q '"maatwebsite/excel"' composer.json || ! grep -q '"barryvdh/laravel-dompdf"' composer.json; then
  composer require maatwebsite/excel barryvdh/laravel-dompdf
fi

mkdir -p app/Exports resources/views/admin/export

# ================= 2. KOLOM STOK DI TABEL OBAT =================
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

# ================= 3. CLASS EXPORT (Laravel Excel) =================
cat > app/Exports/DokterExport.php <<'EOF'
<?php

namespace App\Exports;

use App\Models\User;
use Illuminate\Support\Collection;
use Maatwebsite\Excel\Concerns\FromCollection;
use Maatwebsite\Excel\Concerns\ShouldAutoSize;
use Maatwebsite\Excel\Concerns\WithHeadings;
use Maatwebsite\Excel\Concerns\WithMapping;

class DokterExport implements FromCollection, WithHeadings, WithMapping, ShouldAutoSize
{
    private int $no = 0;

    public function collection(): Collection
    {
        return User::where('role', 'dokter')->with('poli')->orderBy('nama')->get();
    }

    public function headings(): array
    {
        return ['No', 'Nama', 'Email', 'No KTP', 'No HP', 'Alamat', 'Poli'];
    }

    public function map($dokter): array
    {
        return [
            ++$this->no,
            $dokter->nama,
            $dokter->email,
            $dokter->no_ktp,
            $dokter->no_hp,
            $dokter->alamat,
            $dokter->poli->nama_poli ?? '-',
        ];
    }
}
EOF

cat > app/Exports/PasienExport.php <<'EOF'
<?php

namespace App\Exports;

use App\Models\User;
use Illuminate\Support\Collection;
use Maatwebsite\Excel\Concerns\FromCollection;
use Maatwebsite\Excel\Concerns\ShouldAutoSize;
use Maatwebsite\Excel\Concerns\WithHeadings;
use Maatwebsite\Excel\Concerns\WithMapping;

class PasienExport implements FromCollection, WithHeadings, WithMapping, ShouldAutoSize
{
    private int $no = 0;

    public function collection(): Collection
    {
        return User::where('role', 'pasien')->orderBy('nama')->get();
    }

    public function headings(): array
    {
        return ['No', 'No RM', 'Nama', 'Email', 'No KTP', 'No HP', 'Alamat'];
    }

    public function map($pasien): array
    {
        return [
            ++$this->no,
            $pasien->no_rm ?? '-',
            $pasien->nama,
            $pasien->email,
            $pasien->no_ktp,
            $pasien->no_hp,
            $pasien->alamat,
        ];
    }
}
EOF

cat > app/Exports/ObatExport.php <<'EOF'
<?php

namespace App\Exports;

use App\Models\Obat;
use Illuminate\Support\Collection;
use Maatwebsite\Excel\Concerns\FromCollection;
use Maatwebsite\Excel\Concerns\ShouldAutoSize;
use Maatwebsite\Excel\Concerns\WithHeadings;
use Maatwebsite\Excel\Concerns\WithMapping;

class ObatExport implements FromCollection, WithHeadings, WithMapping, ShouldAutoSize
{
    private int $no = 0;

    public function collection(): Collection
    {
        return Obat::orderBy('nama_obat')->get();
    }

    public function headings(): array
    {
        return ['No', 'Nama Obat', 'Kemasan', 'Harga', 'Stok'];
    }

    public function map($obat): array
    {
        return [
            ++$this->no,
            $obat->nama_obat,
            $obat->kemasan,
            $obat->harga,
            $obat->stok,
        ];
    }
}
EOF

# ================= 4. CONTROLLER =================
cat > app/Http/Controllers/Admin/ExportController.php <<'EOF'
<?php

namespace App\Http\Controllers\Admin;

use App\Exports\DokterExport;
use App\Exports\ObatExport;
use App\Exports\PasienExport;
use App\Http\Controllers\Controller;
use Barryvdh\DomPDF\Facade\Pdf;
use Maatwebsite\Excel\Facades\Excel;

class ExportController extends Controller
{
    // ---------- EXCEL ----------
    public function dokterExcel()
    {
        return Excel::download(new DokterExport, 'data-dokter.xlsx');
    }

    public function pasienExcel()
    {
        return Excel::download(new PasienExport, 'data-pasien.xlsx');
    }

    public function obatExcel()
    {
        return Excel::download(new ObatExport, 'data-obat.xlsx');
    }

    // ---------- PDF ----------
    public function dokterPdf()
    {
        return $this->pdf(new DokterExport, 'Data Dokter', 'data-dokter.pdf');
    }

    public function pasienPdf()
    {
        return $this->pdf(new PasienExport, 'Data Pasien', 'data-pasien.pdf');
    }

    public function obatPdf()
    {
        return $this->pdf(new ObatExport, 'Data Obat', 'data-obat.pdf');
    }

    /**
     * PDF memakai class Export yang sama dengan Excel (heading + mapping),
     * jadi isi kolom Excel dan PDF selalu konsisten.
     */
    private function pdf($export, string $title, string $filename)
    {
        $headings = $export->headings();
        $rows = $export->collection()->map(fn ($item) => $export->map($item));

        return Pdf::loadView('admin.export.pdf', compact('title', 'headings', 'rows'))
            ->setPaper('a4', 'landscape')
            ->download($filename);
    }
}
EOF

# ================= 5. TEMPLATE PDF =================
cat > resources/views/admin/export/pdf.blade.php <<'EOF'
<!DOCTYPE html>
<html>
<head>
    <meta charset="utf-8">
    <title>{{ $title }}</title>
    <style>
        body { font-family: DejaVu Sans, sans-serif; font-size: 11px; color: #1e293b; }
        h2 { margin: 0 0 4px; }
        .meta { color: #64748b; margin-bottom: 14px; }
        table { width: 100%; border-collapse: collapse; }
        th { background: #2d4499; color: #fff; text-align: left; padding: 6px 8px; }
        td { border-bottom: 1px solid #e2e8f0; padding: 6px 8px; }
        tr:nth-child(even) td { background: #f8fafc; }
    </style>
</head>
<body>
    <h2>{{ $title }}</h2>
    <div class="meta">Poliklinik &middot; Dicetak {{ now()->format('d/m/Y H:i') }}</div>

    <table>
        <thead>
            <tr>
                @foreach($headings as $heading)
                    <th>{{ $heading }}</th>
                @endforeach
            </tr>
        </thead>
        <tbody>
            @forelse($rows as $row)
                <tr>
                    @foreach($row as $i => $cell)
                        <td>
                            @if($headings[$i] === 'Harga')
                                Rp {{ number_format($cell, 0, ',', '.') }}
                            @else
                                {{ $cell }}
                            @endif
                        </td>
                    @endforeach
                </tr>
            @empty
                <tr><td colspan="{{ count($headings) }}">Tidak ada data</td></tr>
            @endforelse
        </tbody>
    </table>
</body>
</html>
EOF

# ================= 6. ROUTES (sebelum Route::resource biar tidak bentrok) =================
if ! grep -q "ExportController" routes/web.php; then
  perl -0pi -e 's/(use App\\Http\\Controllers\\Admin\\ObatController;)/$1\nuse App\\Http\\Controllers\\Admin\\ExportController;/' routes/web.php
  perl -0pi -e "s/(\n([ \t]*)Route::resource\('polis')/\n\$2Route::get('\/dokter\/export\/excel', [ExportController::class, 'dokterExcel'])->name('dokter.export.excel');\n\$2Route::get('\/dokter\/export\/pdf', [ExportController::class, 'dokterPdf'])->name('dokter.export.pdf');\n\$2Route::get('\/pasien\/export\/excel', [ExportController::class, 'pasienExcel'])->name('pasien.export.excel');\n\$2Route::get('\/pasien\/export\/pdf', [ExportController::class, 'pasienPdf'])->name('pasien.export.pdf');\n\$2Route::get('\/obat\/export\/excel', [ExportController::class, 'obatExcel'])->name('obat.export.excel');\n\$2Route::get('\/obat\/export\/pdf', [ExportController::class, 'obatPdf'])->name('obat.export.pdf');\n\$1/" routes/web.php
fi

# ================= 7. TOMBOL DI HALAMAN INDEX =================
add_buttons () {
  local view="resources/views/admin/$1/index.blade.php" name="$2"
  grep -q "$name.export.excel" "$view" && return
  perl -0pi -e "s/(<a href=\"\{\{ route\('$name\.create'\) \}\}\".*?<\/a>)/<div class=\"flex items-center gap-2\">\n            <a href=\"{{ route('$name.export.excel') }}\" class=\"inline-flex items-center gap-2 px-4 py-2.5 bg-green-600 hover:bg-green-700 text-white text-sm font-semibold rounded-xl transition\">\n                <i class=\"fas fa-file-excel text-xs\"><\/i> Excel\n            <\/a>\n            <a href=\"{{ route('$name.export.pdf') }}\" class=\"inline-flex items-center gap-2 px-4 py-2.5 bg-red-600 hover:bg-red-700 text-white text-sm font-semibold rounded-xl transition\">\n                <i class=\"fas fa-file-pdf text-xs\"><\/i> PDF\n            <\/a>\n            \$1\n        <\/div>/s" "$view"
}
add_buttons dokter dokter
add_buttons pasien pasien
add_buttons obat obat

# ================= 8. MIGRATE & CEK =================
php artisan migrate
php artisan optimize:clear >/dev/null 2>&1 || true
for n in dokter pasien obat; do
  grep -q "$n.export.excel" "resources/views/admin/$n/index.blade.php" && echo "OK tombol $n" || echo "GAGAL tombol $n: tambahkan manual"
done
php artisan route:list --name=export
echo "Selesai. Buka halaman Manajemen Dokter / Pasien / Obat di role admin."
