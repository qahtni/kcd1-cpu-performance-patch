#ifndef KCD_SLOT_H
#define KCD_SLOT_H
/* Function tables of the game's classes. Needs same() (kcd_same.h). */
/* The only place in .rdata that holds this address = the slot in the class's function table. NULL = none, or more than one. */
static BYTE **slot_find(BYTE *base, const BYTE *fn)
{
    IMAGE_NT_HEADERS64 *nt = (void *)(base + ((IMAGE_DOS_HEADER *)(void *)base)->e_lfanew); IMAGE_SECTION_HEADER *s = IMAGE_FIRST_SECTION(nt); BYTE **r = NULL; int i, n = 0;
    for (i = 0; i < nt->FileHeader.NumberOfSections; i++, s++) {
        BYTE **p = (BYTE **)(void *)(base + s->VirtualAddress), **e = p + s->Misc.VirtualSize / 8;
        if (!same(s->Name, ".rdata\0", 7)) continue;
        for (; p < e; p++) if (*p == fn) { r = p; n++; }
    }
    return n == 1 ? r : NULL;
}
static int slot_set(BYTE **slot, void *to) { DWORD old; if (!VirtualProtect(slot, 8, PAGE_READWRITE, &old)) return 0; *(void *volatile *)(void *)slot = to; return 1; }   /* the page stays writable, see kcd_code.h */
#endif
