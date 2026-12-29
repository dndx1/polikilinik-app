#!/usr/bin/env bash
# Data dummy poliklinik (poli, dokter, pasien, obat, jadwal, pendaftaran, pemeriksaan).
# Data lama TIDAK dihapus. Jalankan dari root project.
set -e
[ -f artisan ] || { echo "Jalankan dari root project (folder yang ada file artisan)"; exit 1; }

cat > database/seeders/DummySeeder.php <<'EOF'
<?php

namespace Database\Seeders;

use App\Models\DaftarPoli;
use App\Models\DetailPeriksa;
use App\Models\JadwalPeriksa;
use App\Models\Obat;
use App\Models\Periksa;
use App\Models\Poli;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;

class DummySeeder extends Seeder
{
    private const JASA_DOKTER = 150000;

    public function run(): void
    {
        // ================= POLI =================
        $polis = [];
        foreach ([
            'Umum' => 'Pemeriksaan kesehatan umum dan keluhan ringan',
            'Gigi' => 'Perawatan dan pemeriksaan gigi serta mulut',
            'Anak' => 'Pemeriksaan kesehatan bayi dan anak',
            'Penyakit Dalam' => 'Diagnosis dan pengobatan penyakit organ dalam',
        ] as $nama => $ket) {
            $polis[$nama] = Poli::updateOrCreate(['nama_poli' => $nama], ['keterangan' => $ket]);
        }

        // ================= DOKTER =================
        $dataDokter = [
            ['dokter@gmail.com', 'Dokter', 'Umum', null],
            ['andi@gmail.com', 'dr. Andi Pratama', 'Umum', 'password'],
            ['siti@gmail.com', 'drg. Siti Rahmawati', 'Gigi', 'password'],
            ['budi@gmail.com', 'dr. Budi Santoso, Sp.A', 'Anak', 'password'],
            ['rina@gmail.com', 'dr. Rina Kusuma, Sp.PD', 'Penyakit Dalam', 'password'],
        ];

        $dokters = [];
        foreach ($dataDokter as $i => [$email, $nama, $poli, $password]) {
            $dokter = User::firstOrNew(['email' => $email]);
            $dokter->fill([
                'nama' => $dokter->exists ? $dokter->nama : $nama,
                'alamat' => 'Jl. Imam Bonjol No. ' . (10 + $i) . ', Semarang',
                'no_ktp' => '33740100000' . str_pad($i + 1, 5, '0', STR_PAD_LEFT),
                'no_hp' => '0812300000' . str_pad($i + 1, 2, '0', STR_PAD_LEFT),
                'role' => 'dokter',
                'id_poli' => $polis[$poli]->id,
            ]);
            if (! $dokter->exists) {
                $dokter->password = Hash::make($password);
            }
            $dokter->save();
            $dokters[] = $dokter;
        }

        // ================= PASIEN =================
        $dataPasien = [
            ['pasien@gmail.com', 'Pasien', 'Jl. Pemuda No. 5, Semarang'],
            ['ahmad@gmail.com', 'Ahmad Fauzi', 'Jl. Pandanaran No. 12, Semarang'],
            ['dewi@gmail.com', 'Dewi Lestari', 'Jl. Gajahmada No. 30, Semarang'],
            ['rizky@gmail.com', 'Rizky Ramadhan', 'Jl. Sriwijaya No. 8, Semarang'],
            ['nur@gmail.com', 'Nur Aisyah', 'Jl. Majapahit No. 45, Semarang'],
            ['fajar@gmail.com', 'Fajar Nugroho', 'Jl. Kaligawe No. 3, Semarang'],
            ['putri@gmail.com', 'Putri Ayu Wulandari', 'Jl. Setiabudi No. 77, Semarang'],
            ['hendra@gmail.com', 'Hendra Wijaya', 'Jl. Ngesrep Timur No. 21, Semarang'],
            ['lina@gmail.com', 'Lina Marlina', 'Jl. Tlogosari Raya No. 9, Semarang'],
        ];

        $pasiens = [];
        foreach ($dataPasien as $i => [$email, $nama, $alamat]) {
            $pasien = User::firstOrNew(['email' => $email]);
            $pasien->fill([
                'nama' => $pasien->exists ? $pasien->nama : $nama,
                'alamat' => $alamat,
                'no_ktp' => '33740200000' . str_pad($i + 1, 5, '0', STR_PAD_LEFT),
                'no_hp' => '0857100000' . str_pad($i + 1, 2, '0', STR_PAD_LEFT),
                'no_rm' => $pasien->no_rm ?: '202611-' . str_pad($i + 1, 3, '0', STR_PAD_LEFT),
                'role' => 'pasien',
            ]);
            if (! $pasien->exists) {
                $pasien->password = Hash::make('password');
            }
            $pasien->save();
            $pasiens[] = $pasien;
        }

        // ================= OBAT =================
        $adaStok = Schema::hasColumn('obat', 'stok');
        $obats = [];
        foreach ([
            ['Paracetamol 500mg', 'Strip', 5000, 120],
            ['Amoxicillin 500mg', 'Strip', 12000, 80],
            ['Ibuprofen 400mg', 'Strip', 8000, 60],
            ['Antasida Doen', 'Botol', 15000, 25],
            ['Cetirizine 10mg', 'Strip', 7000, 40],
            ['OBH Combi', 'Botol', 18000, 8],
            ['Vitamin C 500mg', 'Botol', 25000, 50],
            ['Omeprazole 20mg', 'Strip', 20000, 30],
            ['Amlodipine 5mg', 'Strip', 10000, 6],
            ['Metformin 500mg', 'Strip', 9000, 45],
            ['Salep Gentamicin', 'Tube', 22000, 0],
            ['Sirup Paracetamol Anak', 'Botol', 16000, 15],
        ] as [$nama, $kemasan, $harga, $stok]) {
            $data = ['kemasan' => $kemasan, 'harga' => $harga];
            if ($adaStok) {
                $data['stok'] = $stok;
            }
            $obats[$nama] = Obat::updateOrCreate(['nama_obat' => $nama], $data);
        }

        // ================= JADWAL PERIKSA =================
        $hariJam = [
            [['Senin', '08:00', '11:00'], ['Rabu', '13:00', '16:00']],
            [['Selasa', '08:00', '11:00'], ['Kamis', '13:00', '16:00']],
            [['Senin', '13:00', '16:00'], ['Jumat', '08:00', '11:00']],
            [['Selasa', '13:00', '16:00'], ['Sabtu', '08:00', '11:00']],
            [['Rabu', '08:00', '11:00'], ['Jumat', '13:00', '16:00']],
        ];
        $jadwals = [];
        foreach ($dokters as $i => $dokter) {
            foreach ($hariJam[$i] as [$hari, $mulai, $selesai]) {
                $jadwals[] = JadwalPeriksa::firstOrCreate(
                    ['id_dokter' => $dokter->id, 'hari' => $hari],
                    ['jam_mulai' => $mulai, 'jam_selesai' => $selesai]
                );
            }
        }

        // ================= PENDAFTARAN & PEMERIKSAAN =================
        // Hanya dibuat sekali, supaya menjalankan seeder ulang tidak menggandakan riwayat.
        if (DaftarPoli::where('id_pasien', $pasiens[1]->id)->exists()) {
            return;
        }

        // [index pasien, index jadwal, keluhan, hari lalu, obat (null = belum diperiksa), catatan]
        $kunjungan = [
            [0, 0, 'Demam dan pusing sejak 2 hari', 30, ['Paracetamol 500mg', 'Vitamin C 500mg'], 'Istirahat cukup, banyak minum air putih.'],
            [0, 4, 'Gigi geraham kiri berlubang dan nyeri', 18, ['Ibuprofen 400mg'], 'Kontrol 1 minggu lagi untuk penambalan.'],
            [0, 8, 'Nyeri ulu hati setelah makan', 2, null, null],
            [1, 0, 'Batuk berdahak dan pilek', 25, ['OBH Combi', 'Cetirizine 10mg'], 'Hindari minuman dingin.'],
            [1, 9, 'Tekanan darah tinggi, sering sakit kepala', 10, ['Amlodipine 5mg'], 'Kurangi garam, kontrol rutin tiap bulan.'],
            [2, 6, 'Anak demam dan rewel', 20, ['Sirup Paracetamol Anak'], 'Kompres hangat bila suhu di atas 38 derajat.'],
            [2, 2, 'Sakit tenggorokan', 1, null, null],
            [3, 1, 'Maag kambuh', 15, ['Antasida Doen', 'Omeprazole 20mg'], 'Makan teratur, hindari makanan pedas dan asam.'],
            [4, 5, 'Gusi bengkak dan berdarah', 12, ['Amoxicillin 500mg'], 'Antibiotik dihabiskan, sikat gigi perlahan.'],
            [5, 9, 'Gula darah tinggi', 8, ['Metformin 500mg'], 'Diet rendah gula, olahraga ringan 30 menit per hari.'],
            [6, 7, 'Imunisasi dan cek tumbuh kembang anak', 5, ['Vitamin C 500mg'], 'Tumbuh kembang normal sesuai usia.'],
            [7, 3, 'Gatal-gatal dan bersin pagi hari', 3, ['Cetirizine 10mg'], 'Hindari debu dan bulu hewan.'],
            [8, 0, 'Nyeri sendi lutut', 1, null, null],
            [3, 8, 'Lemas dan mudah lelah', 0, null, null],
        ];

        foreach ($kunjungan as [$p, $j, $keluhan, $hariLalu, $namaObat, $catatan]) {
            $tanggal = Carbon::now()->subDays($hariLalu)->setTime(8 + ($p % 4), 15);
            $jadwal = $jadwals[$j];

            $daftar = new DaftarPoli([
                'id_pasien' => $pasiens[$p]->id,
                'id_jadwal' => $jadwal->id,
                'keluhan' => $keluhan,
                'no_antrian' => DaftarPoli::where('id_jadwal', $jadwal->id)->count() + 1,
            ]);
            $daftar->created_at = $tanggal;
            $daftar->updated_at = $tanggal;
            $daftar->save();

            if ($namaObat === null) {
                continue; // belum diperiksa -> status "Menunggu"
            }

            $obatDipakai = collect($namaObat)->map(fn ($n) => $obats[$n]);

            $periksa = Periksa::create([
                'id_daftar_poli' => $daftar->id,
                'tgl_periksa' => $tanggal->copy()->addHour(),
                'catatan' => $catatan,
                'biaya_periksa' => self::JASA_DOKTER + $obatDipakai->sum('harga'),
            ]);

            foreach ($obatDipakai as $obat) {
                DetailPeriksa::create(['id_periksa' => $periksa->id, 'id_obat' => $obat->id]);
            }
        }
    }
}
EOF

# Daftarkan juga di DatabaseSeeder (untuk migrate:fresh --seed)
grep -q "DummySeeder" database/seeders/DatabaseSeeder.php || \
  perl -0pi -e 's/(UserSeeder::class)\s*\n/$1,\n            DummySeeder::class,\n/' database/seeders/DatabaseSeeder.php

php artisan db:seed --class=DummySeeder
echo "Selesai. Akun dokter baru & pasien baru password-nya: password"
