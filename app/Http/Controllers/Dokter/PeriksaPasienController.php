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
