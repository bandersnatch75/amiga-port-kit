# {{TITLE}} (Amiga AGA) - build
VASM   = tools/bin/vasmm68k_mot
VFLAGS = -Fhunkexe -m68020 -nosym -quiet -Isrc -Ibuild/data
HD     = emu/hd
PY     = tools/venv/bin/python
BASE   = src/amiga.i src/config.i src/text.i

# programs copied to emu/hd (= DH0: of FS-UAE); test variants under their own names
# (never a -D option over a Makefile target: make would not rebuild it)
PROGS = DEMO DEMOCHK C2PBENCH SPANBENCH BLITBENCH

all: $(addprefix build/,$(PROGS)) build/WBRUN build/{{GAME}}.info
	@mkdir -p $(HD)
	@for p in $(PROGS); do cp build/$$p $(HD)/; done

build/DEMO: src/demo.s $(BASE) src/c2pbox.i src/input.i src/shot.i
	@mkdir -p build
	$(VASM) $(VFLAGS) $(OPTS) -L build/demo.lst -o $@ $<

# the demo moving by itself, quitting after 500 VBLs: RESULT.TXT, SHOT.BIN
build/DEMOCHK: src/demo.s $(BASE) src/c2pbox.i src/input.i src/shot.i
	@mkdir -p build
	$(VASM) $(VFLAGS) -DAUTOTEST=500 -o $@ $<

# measures for a real machine (docs/hardware-tests.md)
build/C2PBENCH: src/utils/c2pbench.s $(BASE) src/c2p.i
	@mkdir -p build
	$(VASM) $(VFLAGS) $(OPTS) -o $@ $<
build/SPANBENCH: src/utils/spanbench.s $(BASE) src/spanfill.i
	@mkdir -p build
	$(VASM) $(VFLAGS) $(OPTS) -o $@ $<
build/BLITBENCH: src/utils/blitbench.s $(BASE)
	@mkdir -p build
	$(VASM) $(VFLAGS) $(OPTS) -o $@ $<

# the Workbench start of a program, for scripts/wbtest.sh
build/WBRUN: src/wbrun.s
	@mkdir -p build
	$(VASM) $(VFLAGS) -o $@ $<

# the game's icon (tools-py/make_icon.py: a PNG with --png, or the plain picture)
build/{{GAME}}.info: tools-py/make_icon.py
	$(PY) tools-py/make_icon.py $@

# LZB compressor of the data (tools-c/lzb.c; src/lzb.i decompresses in place)
build/lzb: tools-c/lzb.c
	@mkdir -p build
	cc -O2 -o $@ $<

clean:
	rm -rf build

.PHONY: all clean
