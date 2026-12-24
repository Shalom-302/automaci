"""Petit générateur de PDF texte (une police standard, pages A4), sans dépendance.

Sert à l'acte de cession et aux documents du jeu de démonstration. Le PDF produit
est volontairement simple : un titre, des lignes, un pied de page. Il se signe à la
main (CONTRAT.md, hypothèse 6). Ce module ne dépend de rien d'autre : il se teste seul.
"""

_PAGE_WIDTH = 595
_PAGE_HEIGHT = 842
_MARGIN = 56
_LINE_HEIGHT = 16
_MAX_CHARS = 92
_LINES_PER_PAGE = 42


def _escape(text: str) -> bytes:
    """Texte PDF en WinAnsi (accents français compris), parenthèses échappées."""
    raw = text.encode('cp1252', errors='replace')
    return raw.replace(b'\\', b'\\\\').replace(b'(', b'\\(').replace(b')', b'\\)')


def _wrap(line: str) -> list[str]:
    if len(line) <= _MAX_CHARS:
        return [line]
    out: list[str] = []
    current = ''
    for word in line.split(' '):
        while len(word) > _MAX_CHARS:  # mot plus long qu'une ligne (empreinte, lien)
            if current:
                out.append(current)
                current = ''
            out.append(word[:_MAX_CHARS])
            word = word[_MAX_CHARS:]
        candidate = f'{current} {word}' if current else word
        if len(candidate) > _MAX_CHARS:
            out.append(current)
            current = word
        else:
            current = candidate
    if current:
        out.append(current)
    return out


def _page_stream(title: str, lines: list[str], footer: str, number: int, count: int) -> bytes:
    parts: list[bytes] = []
    y = _PAGE_HEIGHT - _MARGIN
    parts.append(b'BT /F2 15 Tf %d %d Td (%s) Tj ET' % (_MARGIN, y, _escape(title)))
    y -= 12
    parts.append(b'0.5 w %d %d m %d %d l S' % (_MARGIN, y, _PAGE_WIDTH - _MARGIN, y))
    y -= 24
    for line in lines:
        if line.startswith('# '):
            parts.append(b'BT /F2 11 Tf %d %d Td (%s) Tj ET' % (_MARGIN, y, _escape(line[2:])))
        elif line:
            parts.append(b'BT /F1 10 Tf %d %d Td (%s) Tj ET' % (_MARGIN, y, _escape(line)))
        y -= _LINE_HEIGHT
    foot = f'{footer}    Page {number}/{count}' if footer else f'Page {number}/{count}'
    parts.append(b'BT /F1 8 Tf %d %d Td (%s) Tj ET' % (_MARGIN, _MARGIN - 20, _escape(foot)))
    return b'\n'.join(parts)


def build_pdf(title: str, lines: list[str], footer: str = '') -> bytes:
    """Construit un PDF. Une ligne qui commence par « # » est un intertitre en gras."""
    wrapped: list[str] = []
    for line in lines:
        if line.startswith('# '):
            wrapped.append(line)
        else:
            wrapped.extend(_wrap(line))
    pages = [wrapped[i:i + _LINES_PER_PAGE] for i in range(0, len(wrapped), _LINES_PER_PAGE)] or [[]]

    # Objets : 1 catalogue, 2 arbre des pages, 3 et 4 polices, puis (page, contenu) par page.
    objects: dict[int, bytes] = {
        1: b'<< /Type /Catalog /Pages 2 0 R >>',
        3: b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
        4: b'<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
    }
    kids: list[bytes] = []
    for index, page_lines in enumerate(pages):
        page_id = 5 + index * 2
        content_id = page_id + 1
        stream = _page_stream(title, page_lines, footer, index + 1, len(pages))
        objects[page_id] = (
            b'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 %d %d] '
            b'/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents %d 0 R >>'
            % (_PAGE_WIDTH, _PAGE_HEIGHT, content_id)
        )
        objects[content_id] = b'<< /Length %d >>\nstream\n%s\nendstream' % (len(stream), stream)
        kids.append(b'%d 0 R' % page_id)
    objects[2] = b'<< /Type /Pages /Kids [%s] /Count %d >>' % (b' '.join(kids), len(pages))

    out = bytearray(b'%PDF-1.4\n%\xe2\xe3\xcf\xd3\n')
    offsets: dict[int, int] = {}
    for obj_id in sorted(objects):
        offsets[obj_id] = len(out)
        out += b'%d 0 obj\n%s\nendobj\n' % (obj_id, objects[obj_id])
    xref_at = len(out)
    size = max(objects) + 1
    out += b'xref\n0 %d\n' % size
    out += b'0000000000 65535 f \n'
    for obj_id in range(1, size):
        out += b'%010d 00000 n \n' % offsets[obj_id]
    out += b'trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n' % (size, xref_at)
    return bytes(out)
