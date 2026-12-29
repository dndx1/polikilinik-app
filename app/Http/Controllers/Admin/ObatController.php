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
