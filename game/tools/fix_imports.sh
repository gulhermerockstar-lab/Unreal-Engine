#!/bin/bash
# Texturas do mundo: comprimidas para a GPU e com mipmaps. Rode depois de acrescentar texturas.
cd "$(dirname "$0")/.."
for f in assets/textures/*/*.import; do
  sed -i 's/^compress\/mode=.*/compress\/mode=2/; s/^mipmaps\/generate=.*/mipmaps\/generate=true/; s/^detect_3d\/compress_to=.*/detect_3d\/compress_to=0/' "$f"
  case $f in */normal.*) sed -i 's/^compress\/normal_map=.*/compress\/normal_map=1/' "$f" ;; esac
done
