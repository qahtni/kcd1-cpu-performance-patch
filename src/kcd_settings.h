#ifndef KCD_SETTINGS_H
#define KCD_SETTINGS_H
/* Lines of a settings or command file. Read the file with kcd_files.h. */
/* The value of "Name = value" or "name value"; 'name' is given in lower case. NULL = the line is about something else. */
static char *setting(char *s, const char *name)
{
    while (*name) { char c = *s++; if (c >= 'A' && c <= 'Z') c = (char)(c + 32); if (c != *name++) return NULL; }
    if (*s != ' ' && *s != '\t' && *s != '=') return NULL;
    while (*s == ' ' || *s == '\t' || *s == '=') s++;
    return s;
}
/* 0, no, false, off = 0; anything else = 1; no value (or only a comment): stays as it is now. */
static int is_on(const char *v, int now)
{
    if (*v == 0 || *v == ';' || *v == '#') return now;
    return !(*v == '0' || *v == 'n' || *v == 'N' || *v == 'f' || *v == 'F' || ((*v == 'o' || *v == 'O') && (v[1] == 'f' || v[1] == 'F')));
}
#endif
