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
