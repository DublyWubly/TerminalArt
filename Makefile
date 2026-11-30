# Makefile - build and run TermPaint.
#
#   make                        build the NASM version into build/termpaint
#   make run                    run the NASM version on tests/PurdueLogo.png
#   make run IMG=path/to.jpg    run it on any image (converted to .tpr first)
#   make py                     run the Python prototype on tests/PurdueLogo.png
#   make py IMG=path/to.jpg     run the Python prototype on any image
#   make tpr IMG=path/to.jpg    only convert the image to build/<name>.tpr
#   make clean                  delete build/
#
# Override the tools if needed: make PYTHON=python3.12 NASM=/path/to/nasm

NASM      ?= nasm
PYTHON    ?= python3
NASMFLAGS  = -f elf64 -g -F dwarf -I include/

SRC = $(wildcard src/*.asm)
OBJ = $(patsubst src/%.asm,build/%.o,$(SRC))
INC = $(wildcard include/*.inc)

IMG ?= tests/PurdueLogo.png
TPR  = build/$(basename $(notdir $(IMG))).tpr

all: build/termpaint

# link every object into one program
build/termpaint: $(OBJ)
	ld -o $@ $^

# assemble one .asm (rebuilt when it or any include changes)
build/%.o: src/%.asm $(INC) | build
	$(NASM) $(NASMFLAGS) $< -o $@

build:
	mkdir -p build

# image -> .tpr with the Python preprocessor
tpr: $(TPR)
$(TPR): $(IMG) | build
	$(PYTHON) src/prototype/preprocess.py $< $@

run: build/termpaint $(TPR)
	./build/termpaint $(TPR)

py:
	$(PYTHON) src/prototype/termpaint.py $(IMG)

clean:
	rm -rf build

.PHONY: all tpr run py clean
