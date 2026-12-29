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
                ->with('error', 'Pendaftaran ini belum diperiksa dokter.');
        }

        $totalObat = $periksa->detailPeriksas->sum(fn ($detail) => $detail->obat->harga ?? 0);
        $jasaDokter = $periksa->biaya_periksa - $totalObat;

        return view('pasien.riwayat.show', compact('daftar', 'periksa', 'totalObat', 'jasaDokter'));
    }
}
