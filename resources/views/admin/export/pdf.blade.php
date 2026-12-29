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
