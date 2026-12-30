#ifndef VERSION_H
#define VERSION_H

/* The revision is the number of commits in the repository */
#define HANDLER_VERSION  1
#define HANDLER_REVISION 62
#define HANDLER_DATE     "30.12.2026"
#define HANDLER_NAME     "Virtio9PFS-handler"

/* Helper macros for stringification */
#define STR(x) #x
#define XSTR(x) STR(x)

/*
 * Standard AmigaOS version string: $VER: name version.revision (date)
 * Combined using string literal concatenation.
 */
#define HANDLER_VERSION_STRING \
    HANDLER_NAME " " XSTR(HANDLER_VERSION) "." XSTR(HANDLER_REVISION) " (" HANDLER_DATE ")"

#endif /* VERSION_H */
