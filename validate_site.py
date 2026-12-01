"""Offline structural/link checks: python validate_site.py (stdlib only)."""
from collections import Counter
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import unquote, urlsplit
import sys

ROOT = Path(__file__).resolve().parent
VOID = set('area base br col embed hr img input link meta param source track wbr'.split())


class Page(HTMLParser):
    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.ids, self.links, self.errors, self.stack = [], [], [], []

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if 'id' in attrs:
            self.ids.append(attrs['id'])
        for key in ('href', 'src'):
            if attrs.get(key):
                self.links.append(attrs[key])
        if tag == 'img' and not attrs.get('alt'):
            self.errors.append('image without descriptive alt')
        if tag not in VOID:
            self.stack.append(tag)

    def handle_endtag(self, tag):
        if not self.stack or self.stack[-1] != tag:
            self.errors.append(f'mismatched closing tag: {tag}')
        else:
            self.stack.pop()


def main():
    pages = {}
    errors = []
    for path in ROOT.glob('*.html'):
        page = Page()
        page.feed(path.read_text(encoding='utf-8-sig'))
        pages[path.resolve()] = page
        errors.extend(f'{path.name}: {e}' for e in page.errors)
        errors.extend(f'{path.name}: duplicate id {k}'
                      for k, n in Counter(page.ids).items() if n > 1)
        if page.stack:
            errors.append(f'{path.name}: unclosed tags {page.stack}')
    for path, page in pages.items():
        for link in page.links:
            url = urlsplit(link)
            if url.scheme or url.netloc:
                continue
            target = (path.parent / unquote(url.path)).resolve() if url.path else path
            if not target.exists():
                errors.append(f'{path.name}: missing local target {link}')
            elif url.fragment and target in pages and unquote(url.fragment) not in pages[target].ids:
                errors.append(f'{path.name}: missing fragment {link}')
    print('\n'.join(errors) if errors else f'PASS: {len(pages)} HTML pages, local links, IDs, nesting and image alt text')
    return bool(errors)


if __name__ == '__main__':
    sys.exit(main())
