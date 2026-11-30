/* SPDX-License-Identifier: BSD-2-Clause */
/*
 * Is the installed /usr/lib/dyld usable with this machine's shared cache?  A Mach-O program (no Apple header) that goes through what libdyld of the cache asks
 * of dyld: it loads libSystem to start, then dlopens Foundation, looks a symbol up and counts the images.  Exit status 0: usable.  The image runs it before it
 * keeps pearOS' dyld in place of the Mac's (iso: rc.d/wsbsd_macdeps).
 */
extern long write(int, const void *, unsigned long);
extern void *dlopen(const char *, int);
extern void *dlsym(void *, const char *);
extern unsigned int _dyld_image_count(void);

int
main(void)
{
	void *f = dlopen("/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation", 2 /* RTLD_NOW */);
	if (!f || !dlsym(f, "NSLog") || !dlsym((void *)-2 /* RTLD_DEFAULT */, "NSStringFromClass") || _dyld_image_count() < 3) {
		write(2, "dyldcheck: failed\n", 18);
		return 1;
	}
	write(1, "dyldcheck: ok\n", 14);
	return 0;
}
