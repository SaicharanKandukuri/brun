CC ?= cc
CFLAGS ?= -O2
CPPFLAGS ?=
PREFIX ?= /opt/brun
DESTDIR ?=
HYBRIS_PREFIX ?= $(PREFIX)

WARNINGS := -Wall -Wextra -Werror

.PHONY: all check install clean

all: .build/libbrun.so.0 .build/brun-probe

.build/libbrun.so.0: src/brun.c include/brun.h
	mkdir -p .build
	$(CC) $(CPPFLAGS) $(CFLAGS) $(WARNINGS) -fPIC -shared \
		-Wl,-soname,libbrun.so.0 -Iinclude $< \
		-L$(HYBRIS_PREFIX)/lib -lhybris-common -o $@

.build/brun-probe: tools/brun-probe.c .build/libbrun.so.0
	$(CC) $(CPPFLAGS) $(CFLAGS) $(WARNINGS) -Iinclude $< \
		-L.build -L$(HYBRIS_PREFIX)/lib \
		-Wl,-rpath-link,$(HYBRIS_PREFIX)/lib \
		-l:libbrun.so.0 -lhybris-common -o $@

check: .build/test-loader
	./.build/test-loader

.build/test-loader: tests/test_loader.c src/brun.c include/brun.h
	mkdir -p .build
	$(CC) $(CPPFLAGS) $(CFLAGS) $(WARNINGS) -Iinclude \
		tests/test_loader.c src/brun.c -o $@

install: all
	install -d $(DESTDIR)$(PREFIX)/include $(DESTDIR)$(PREFIX)/lib \
		$(DESTDIR)$(PREFIX)/bin
	install -m 0644 include/brun.h $(DESTDIR)$(PREFIX)/include/
	install -m 0755 .build/libbrun.so.0 $(DESTDIR)$(PREFIX)/lib/
	ln -sfn libbrun.so.0 $(DESTDIR)$(PREFIX)/lib/libbrun.so
	install -m 0755 .build/brun-probe $(DESTDIR)$(PREFIX)/bin/

clean:
	rm -rf .build
