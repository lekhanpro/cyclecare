from pathlib import Path
p=Path(__file__).parent/'logging-refinement.js'
s=p.read_text(encoding='utf8')
s=s.replace("logEscape(logValue(field)||'')","logEscape(logValue(field)??'')")
p.write_text(s,encoding='utf8')
print('Explicit zero remains visible when reopening a numeric field.')
