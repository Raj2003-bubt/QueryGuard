# =====================================================================
#  QueryGuard — Mini SQL Compiler (Flex + Bison + GNU C)
#  Build inside Linux / WSL Ubuntu:   make        (build)
#                                     make test   (regression tests)
#                                     make asan   (tests under AddressSanitizer + UBSan)
#                                     make qa     (each sanitizer alone, robustness, coverage)
#                                     make clean  (remove generated files)
#  Tools can be overridden:  make FLEX=/path/flex BISON=/path/bison CC=gcc-13
# =====================================================================

FLEX      ?= flex
BISON     ?= bison
CC        := gcc

SRC_DIR   := src
BUILD_DIR := build
TARGET    := queryguard

CPPFLAGS  := -I$(SRC_DIR) -I$(BUILD_DIR) -D_POSIX_C_SOURCE=200809L
CFLAGS    := -std=c11 -O2 -g -Wall -Wextra -Wpedantic -Wshadow -Wstrict-prototypes
LDFLAGS   :=
LDLIBS    :=

# Hand-written C modules (add new modules here, e.g. ast.c schema.c semantic.c)
C_MODULES := main diag ast schema semantic

HEADERS   := $(wildcard $(SRC_DIR)/*.h)
GEN_C     := $(BUILD_DIR)/parser.tab.c $(BUILD_DIR)/lex.yy.c
GEN_H     := $(BUILD_DIR)/parser.tab.h
OBJS      := $(C_MODULES:%=$(BUILD_DIR)/%.o) $(BUILD_DIR)/parser.tab.o $(BUILD_DIR)/lex.yy.o

.PHONY: all clean test asan qa versions help

all: $(TARGET)

# ---- link -------------------------------------------------------------
$(TARGET): $(OBJS)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^ $(LDLIBS)

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

# ---- Bison: grammar -> LALR(1) parser (+ token header, + state report) --
$(BUILD_DIR)/parser.tab.c: $(SRC_DIR)/parser.y | $(BUILD_DIR)
	$(BISON) -Wall -d -v -o $@ $<

$(BUILD_DIR)/parser.tab.h: $(BUILD_DIR)/parser.tab.c ;

# ---- Flex: token rules -> scanner (needs token codes from Bison) -------
$(BUILD_DIR)/lex.yy.c: $(SRC_DIR)/lexer.l $(GEN_H) | $(BUILD_DIR)
	$(FLEX) -o $@ $<

# ---- compile ----------------------------------------------------------
$(BUILD_DIR)/%.o: $(SRC_DIR)/%.c $(HEADERS) $(GEN_H) | $(BUILD_DIR)
	$(CC) $(CPPFLAGS) $(CFLAGS) -c -o $@ $<

$(BUILD_DIR)/parser.tab.o: $(BUILD_DIR)/parser.tab.c $(HEADERS) $(GEN_H)
	$(CC) $(CPPFLAGS) $(CFLAGS) -c -o $@ $<

$(BUILD_DIR)/lex.yy.o: $(BUILD_DIR)/lex.yy.c $(HEADERS) $(GEN_H)
	$(CC) $(CPPFLAGS) $(CFLAGS) -c -o $@ $<

# ---- tests ------------------------------------------------------------
test: $(TARGET)
	bash tests/run_tests.sh ./$(TARGET)

# Separate build tree so sanitizer objects never mix with normal ones.
# Any sanitizer finding exits with 99, which no test expects, so the test fails.
asan:
	$(MAKE) BUILD_DIR=build-asan TARGET=queryguard-asan \
	        CFLAGS="-std=c11 -O1 -g -Wall -Wextra -fsanitize=address,undefined -fno-omit-frame-pointer" \
	        LDFLAGS="-fsanitize=address,undefined"
	ASAN_OPTIONS=detect_leaks=1:exitcode=99 LSAN_OPTIONS=exitcode=99 \
	UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1:exitcode=99 \
	        bash tests/run_tests.sh ./queryguard-asan

# Extra QA: each sanitizer separately, robustness inputs, gcov coverage (see scripts/qa.sh).
qa:
	bash scripts/qa.sh qa

versions:
	@$(FLEX) --version | head -n 1
	@$(BISON) --version | head -n 1
	@$(CC) --version | head -n 1
	@$(MAKE) --version | head -n 1

clean:
	rm -rf build build-asan build-qa-* queryguard queryguard-asan tests/last_run.log

help:
	@echo "Targets: all (default), test, asan, qa, versions, clean"
