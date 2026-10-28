<?php

namespace App\Http\Controllers\Dokter;

use App\Http\Controllers\Controller;
use App\Models\JadwalPeriksa;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Validation\Rule;

class JadwalPeriksaController extends Controller
{
    public function index()
    {
        $jadwalPeriksas = JadwalPeriksa::where('id_dokter', Auth::id())
            ->orderBy('hari')
            ->get();

        return view('dokter.jadwal-periksa.index', compact('jadwalPeriksas'));
    }

    public function create()
    {
        return view('dokter.jadwal-periksa.create');
    }

    private function validateJadwal(Request $request)
    {
        foreach (['jam_mulai', 'jam_selesai'] as $field) {
            $time = $request->input($field);

            if (is_string($time)) {
                $request->merge([
                    $field => preg_replace('/\\s+/', '', trim($time)),
                ]);
            }
        }

        return $request->validate([
            'hari' => [
                'required',
                Rule::in([
                    'Senin', 'Selasa', 'Rabu', 'Kamis',
                    'Jumat', 'Sabtu', 'Minggu',
                ]),
            ],
            'jam_mulai' => ['required', 'date_format:H:i,H:i:s'],
            'jam_selesai' => [
                'required',
                'date_format:H:i,H:i:s',
                'after:jam_mulai',
            ],
        ]);
    }

    public function store(Request $request)
    {
        $validated = $this->validateJadwal($request);

        JadwalPeriksa::create([
            'id_dokter' => Auth::id(),
            'hari' => $validated['hari'],
            'jam_mulai' => $validated['jam_mulai'],
            'jam_selesai' => $validated['jam_selesai'],
        ]);

        return redirect()
            ->route('jadwal-periksa.index')
            ->with('message', 'Jadwal periksa berhasil ditambahkan.')
            ->with('type', 'success');
    }

    public function edit(string $id)
    {
        $jadwalPeriksa = JadwalPeriksa::where('id_dokter', Auth::id())
            ->findOrFail($id);

        return view('dokter.jadwal-periksa.edit', compact('jadwalPeriksa'));
    }

    public function update(Request $request, string $id)
    {
        $validated = $this->validateJadwal($request);

        $jadwalPeriksa = JadwalPeriksa::where('id_dokter', Auth::id())
            ->findOrFail($id);

        $jadwalPeriksa->update($validated);

        return redirect()
            ->route('jadwal-periksa.index')
            ->with('message', 'Jadwal periksa berhasil diperbarui.')
            ->with('type', 'success');
    }

    public function destroy(string $id)
    {
        $jadwalPeriksa = JadwalPeriksa::where('id_dokter', Auth::id())
            ->findOrFail($id);

        $jadwalPeriksa->delete();

        return redirect()
            ->route('jadwal-periksa.index')
            ->with('message', 'Jadwal periksa berhasil dihapus.')
            ->with('type', 'success');
    }
}
