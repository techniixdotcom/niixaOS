typedef unsigned long long UINT64;
typedef unsigned int UINT32;
typedef unsigned short UINT16;
typedef unsigned char UINT8;
typedef UINT64 UINTN;
typedef UINTN EFI_STATUS;
typedef void *EFI_HANDLE;
typedef UINT16 CHAR16;
typedef UINT8 BOOLEAN;

#define EFIAPI __attribute__((ms_abi))
#define ERR(x) ((EFI_STATUS)(0x8000000000000000ULL | (x)))
#define EFI_SUCCESS 0
#define EFI_INVALID_PARAMETER ERR(2)
#define EFI_BUFFER_TOO_SMALL ERR(5)
#define EFI_NOT_FOUND ERR(14)

#define VAR_NV_BS_RT 7
#define BY_PROTOCOL 2
#define LOADER_DATA 2

typedef struct { UINT32 d1; UINT16 d2, d3; UINT8 d4[8]; } EFI_GUID;

typedef struct { UINT64 Signature; UINT32 Revision, HeaderSize, CRC32, Reserved; } EFI_TABLE_HEADER;

typedef struct { UINT8 Type, SubType, Length[2]; } EFI_DEVICE_PATH;

typedef struct SIMPLE_TEXT_OUTPUT {
    void *Reset;
    EFI_STATUS (EFIAPI *OutputString)(struct SIMPLE_TEXT_OUTPUT *self, CHAR16 *text);
} SIMPLE_TEXT_OUTPUT;

typedef struct {
    EFI_TABLE_HEADER Hdr;
    void *GetTime, *SetTime, *GetWakeupTime, *SetWakeupTime, *SetVirtualAddressMap, *ConvertPointer;
    EFI_STATUS (EFIAPI *GetVariable)(CHAR16 *name, EFI_GUID *vendor, UINT32 *attributes, UINTN *size, void *data);
    EFI_STATUS (EFIAPI *GetNextVariableName)(UINTN *size, CHAR16 *name, EFI_GUID *vendor);
    EFI_STATUS (EFIAPI *SetVariable)(CHAR16 *name, EFI_GUID *vendor, UINT32 attributes, UINTN size, void *data);
} EFI_RUNTIME_SERVICES;

typedef struct {
    EFI_TABLE_HEADER Hdr;
    void *RaiseTPL, *RestoreTPL, *AllocatePages, *FreePages, *GetMemoryMap;
    EFI_STATUS (EFIAPI *AllocatePool)(UINT32 type, UINTN size, void **buffer);
    EFI_STATUS (EFIAPI *FreePool)(void *buffer);
    void *CreateEvent, *SetTimer, *WaitForEvent, *SignalEvent, *CloseEvent, *CheckEvent;
    void *InstallProtocolInterface, *ReinstallProtocolInterface, *UninstallProtocolInterface;
    EFI_STATUS (EFIAPI *HandleProtocol)(EFI_HANDLE handle, EFI_GUID *protocol, void **interface);
    void *Reserved, *RegisterProtocolNotify, *LocateHandle, *LocateDevicePath, *InstallConfigurationTable;
    EFI_STATUS (EFIAPI *LoadImage)(BOOLEAN boot_policy, EFI_HANDLE parent, EFI_DEVICE_PATH *path,
                                  void *source, UINTN size, EFI_HANDLE *image);
    EFI_STATUS (EFIAPI *StartImage)(EFI_HANDLE image, UINTN *exit_data_size, CHAR16 **exit_data);
    void *Exit;
    EFI_STATUS (EFIAPI *UnloadImage)(EFI_HANDLE image);
    void *ExitBootServices, *GetNextMonotonicCount;
    EFI_STATUS (EFIAPI *Stall)(UINTN microseconds);
    void *SetWatchdogTimer, *ConnectController, *DisconnectController, *OpenProtocol, *CloseProtocol;
    void *OpenProtocolInformation, *ProtocolsPerHandle;
    EFI_STATUS (EFIAPI *LocateHandleBuffer)(UINT32 search, EFI_GUID *protocol, void *key, UINTN *count,
                                           EFI_HANDLE **buffer);
} EFI_BOOT_SERVICES;

typedef struct {
    EFI_TABLE_HEADER Hdr;
    CHAR16 *FirmwareVendor;
    UINT32 FirmwareRevision;
    EFI_HANDLE ConsoleInHandle;
    void *ConIn;
    EFI_HANDLE ConsoleOutHandle;
    SIMPLE_TEXT_OUTPUT *ConOut;
    EFI_HANDLE StandardErrorHandle;
    void *StdErr;
    EFI_RUNTIME_SERVICES *RuntimeServices;
    EFI_BOOT_SERVICES *BootServices;
} EFI_SYSTEM_TABLE;

typedef struct {
    UINT32 Revision;
    EFI_HANDLE ParentHandle;
    EFI_SYSTEM_TABLE *SystemTable;
    EFI_HANDLE DeviceHandle;
    EFI_DEVICE_PATH *FilePath;
    void *Reserved;
    UINT32 LoadOptionsSize;
    void *LoadOptions;
} EFI_LOADED_IMAGE;

static EFI_GUID LOADED_IMAGE_GUID = { 0x5b1b31a1, 0x9562, 0x11d2, { 0x8e, 0x3f, 0x00, 0xa0, 0xc9, 0x69, 0x72, 0x3b } };
static EFI_GUID DEVICE_PATH_GUID = { 0x09576e91, 0x6d3f, 0x11d2, { 0x8e, 0x39, 0x00, 0xa0, 0xc9, 0x69, 0x72, 0x3b } };
static EFI_GUID SIMPLE_FS_GUID = { 0x964e5b22, 0x6459, 0x11d2, { 0x8e, 0x39, 0x00, 0xa0, 0xc9, 0x69, 0x72, 0x3b } };
static EFI_GUID GLOBAL_GUID = { 0x8be4df61, 0x93ca, 0x11d2, { 0xaa, 0x0d, 0x00, 0xe0, 0x98, 0x03, 0x2b, 0x8c } };

static CHAR16 WINDOWS_PATH[] = u"\\EFI\\Microsoft\\Boot\\bootmgfw.efi";

static const CHAR16 *MENU_LABELS[] = { u"niixaOS (Limine)", u"NiiX Arch (Limine)" };

static EFI_SYSTEM_TABLE *ST;
static EFI_BOOT_SERVICES *BS;
static EFI_RUNTIME_SERVICES *RT;

void *memcpy(void *dst, const void *src, UINTN n) {
    UINT8 *d = dst;
    const UINT8 *s = src;
    while (n--)
        *d++ = *s++;
    return dst;
}

void *memset(void *dst, int c, UINTN n) {
    UINT8 *d = dst;
    while (n--)
        *d++ = (UINT8)c;
    return dst;
}

static void say(CHAR16 *text) {
    if (ST->ConOut)
        ST->ConOut->OutputString(ST->ConOut, text);
}

static UINTN str_len(const CHAR16 *s) {
    UINTN n = 0;
    while (s[n])
        n++;
    return n;
}

static int guid_eq(const EFI_GUID *a, const EFI_GUID *b) {
    const UINT8 *x = (const UINT8 *)a, *y = (const UINT8 *)b;
    for (int i = 0; i < 16; i++)
        if (x[i] != y[i])
            return 0;
    return 1;
}

static UINTN node_len(const EFI_DEVICE_PATH *n) {
    return n->Length[0] | (n->Length[1] << 8);
}

static int is_end(const EFI_DEVICE_PATH *n) {
    return n->Type == 0x7f && n->SubType == 0xff;
}

static const EFI_DEVICE_PATH *next_node(const EFI_DEVICE_PATH *n) {
    return (const EFI_DEVICE_PATH *)((const UINT8 *)n + node_len(n));
}

static UINTN path_size(const EFI_DEVICE_PATH *p) {
    UINTN size = 0;
    for (int guard = 0; guard < 64 && !is_end(p); guard++) {
        UINTN len = node_len(p);
        if (len < 4)
            return 0;
        size += len;
        p = next_node(p);
    }
    return is_end(p) ? size : 0;
}

static int parse_guid(const CHAR16 *s, UINT8 out[16]) {
    UINT8 raw[16];
    int n = 0;
    for (; *s && n < 32; s++) {
        int v;
        if (*s == '-')
            continue;
        if (*s >= '0' && *s <= '9')
            v = *s - '0';
        else if (*s >= 'a' && *s <= 'f')
            v = *s - 'a' + 10;
        else if (*s >= 'A' && *s <= 'F')
            v = *s - 'A' + 10;
        else
            break;
        if (n % 2 == 0)
            raw[n / 2] = (UINT8)(v << 4);
        else
            raw[n / 2] |= (UINT8)v;
        n++;
    }
    if (n != 32)
        return 0;

    static const int order[16] = { 3, 2, 1, 0, 5, 4, 7, 6, 8, 9, 10, 11, 12, 13, 14, 15 };
    for (int i = 0; i < 16; i++)
        out[i] = raw[order[i]];
    return 1;
}

static int is_partition(const EFI_DEVICE_PATH *p, const UINT8 guid[16]) {
    for (int guard = 0; guard < 64 && !is_end(p) && node_len(p) >= 4; guard++) {

        if (p->Type == 4 && p->SubType == 1 && node_len(p) >= 42) {
            const UINT8 *b = (const UINT8 *)p;
            if (b[41] == 2) {
                int same = 1;
                for (int i = 0; i < 16; i++)
                    if (b[24 + i] != guid[i])
                        same = 0;
                if (same)
                    return 1;
            }
        }
        p = next_node(p);
    }
    return 0;
}

static EFI_STATUS load_windows(EFI_HANDLE image, EFI_HANDLE fs, EFI_HANDLE *windows) {
    EFI_DEVICE_PATH *dev = 0, *full = 0;
    EFI_STATUS status = BS->HandleProtocol(fs, &DEVICE_PATH_GUID, (void **)&dev);
    if (status != EFI_SUCCESS || dev == 0)
        return EFI_NOT_FOUND;
    UINTN dev_size = path_size(dev);
    if (dev_size == 0)
        return EFI_NOT_FOUND;
    UINTN name_size = (str_len(WINDOWS_PATH) + 1) * sizeof(CHAR16);
    UINTN file_size = 4 + name_size;
    status = BS->AllocatePool(LOADER_DATA, dev_size + file_size + 4, (void **)&full);
    if (status != EFI_SUCCESS)
        return status;
    UINT8 *at = (UINT8 *)full;
    memcpy(at, dev, dev_size);
    at += dev_size;

    at[0] = 4;
    at[1] = 4;
    at[2] = (UINT8)(file_size & 0xff);
    at[3] = (UINT8)(file_size >> 8);
    memcpy(at + 4, WINDOWS_PATH, name_size);
    at += file_size;
    at[0] = 0x7f;
    at[1] = 0xff;
    at[2] = 4;
    at[3] = 0;
    status = BS->LoadImage(0, image, full, 0, 0, windows);
    BS->FreePool(full);
    return status;
}

static EFI_STATUS find_windows(EFI_HANDLE image, EFI_LOADED_IMAGE *self, EFI_HANDLE *windows) {
    UINT8 want[16];
    int have_want = 0;
    if (self->LoadOptions && self->LoadOptionsSize >= 2 * 9) {

        static const CHAR16 key[] = u"partuuid=";
        const CHAR16 *opt = self->LoadOptions;
        UINTN chars = self->LoadOptionsSize / 2;
        for (UINTN i = 0; i + 9 <= chars && !have_want; i++) {
            int match = 1;
            for (int k = 0; k < 9; k++)
                if (opt[i + k] != key[k])
                    match = 0;
            if (match)
                have_want = parse_guid(opt + i + 9, want);
        }
    }

    UINTN count = 0;
    EFI_HANDLE *handles = 0;
    EFI_STATUS status = BS->LocateHandleBuffer(BY_PROTOCOL, &SIMPLE_FS_GUID, 0, &count, &handles);
    if (status != EFI_SUCCESS)
        count = 0;

    if (have_want) {
        for (UINTN i = 0; i < count; i++) {
            EFI_DEVICE_PATH *dev = 0;
            if (BS->HandleProtocol(handles[i], &DEVICE_PATH_GUID, (void **)&dev) == EFI_SUCCESS && dev
                && is_partition(dev, want) && load_windows(image, handles[i], windows) == EFI_SUCCESS) {
                BS->FreePool(handles);
                return EFI_SUCCESS;
            }
        }
    }
    if (self->DeviceHandle && load_windows(image, self->DeviceHandle, windows) == EFI_SUCCESS) {
        if (handles)
            BS->FreePool(handles);
        return EFI_SUCCESS;
    }
    for (UINTN i = 0; i < count; i++) {
        if (handles[i] != self->DeviceHandle && load_windows(image, handles[i], windows) == EFI_SUCCESS) {
            BS->FreePool(handles);
            return EFI_SUCCESS;
        }
    }
    if (handles)
        BS->FreePool(handles);
    return EFI_NOT_FOUND;
}

static void boot_name(UINT16 num, CHAR16 name[9]) {
    static const CHAR16 hex[] = u"0123456789ABCDEF";
    name[0] = 'B';
    name[1] = 'o';
    name[2] = 'o';
    name[3] = 't';
    for (int i = 0; i < 4; i++)
        name[4 + i] = hex[(num >> (12 - 4 * i)) & 0xf];
    name[8] = 0;
}

static int is_menu_entry(UINT16 num) {
    CHAR16 name[9];
    UINT8 data[512];
    UINTN size = sizeof(data);
    UINT32 attr = 0;
    boot_name(num, name);
    if (RT->GetVariable(name, &GLOBAL_GUID, &attr, &size, data) != EFI_SUCCESS || size < 8)
        return 0;

    const CHAR16 *desc = (const CHAR16 *)(data + 6);
    UINTN max = (size - 6) / 2;
    for (UINTN l = 0; l < sizeof(MENU_LABELS) / sizeof(MENU_LABELS[0]); l++) {
        UINTN n = str_len(MENU_LABELS[l]);
        if (n < max && desc[n] == 0) {
            int same = 1;
            for (UINTN i = 0; i < n; i++)
                if (desc[i] != MENU_LABELS[l][i])
                    same = 0;
            if (same)
                return 1;
        }
    }
    return 0;
}

static int hex4(const CHAR16 *s, UINT16 *out) {
    UINT16 v = 0;
    for (int i = 0; i < 4; i++) {
        CHAR16 c = s[i];
        int d;
        if (c >= '0' && c <= '9')
            d = c - '0';
        else if (c >= 'A' && c <= 'F')
            d = c - 'A' + 10;
        else if (c >= 'a' && c <= 'f')
            d = c - 'a' + 10;
        else
            return 0;
        v = (UINT16)(v << 4 | d);
    }
    *out = v;
    return 1;
}

static int menu_entry(void) {
    CHAR16 *name = 0;
    UINTN cap = 256;
    if (BS->AllocatePool(LOADER_DATA, cap, (void **)&name) == EFI_SUCCESS) {
        name[0] = 0;
        EFI_GUID vendor = { 0 };
        for (int guard = 0; guard < 4096; guard++) {
            UINTN size = cap;
            EFI_STATUS status = RT->GetNextVariableName(&size, name, &vendor);
            if (status == EFI_BUFFER_TOO_SMALL) {
                CHAR16 *bigger = 0;
                if (BS->AllocatePool(LOADER_DATA, size, (void **)&bigger) != EFI_SUCCESS)
                    break;
                memcpy(bigger, name, cap);
                BS->FreePool(name);
                name = bigger;
                cap = size;
                continue;
            }
            if (status != EFI_SUCCESS)
                break;
            UINT16 num;
            if (guid_eq(&vendor, &GLOBAL_GUID) && str_len(name) == 8 && name[0] == 'B' && name[1] == 'o'
                && name[2] == 'o' && name[3] == 't' && hex4(name + 4, &num) && is_menu_entry(num)) {
                BS->FreePool(name);
                return num;
            }
        }
        BS->FreePool(name);
    }
    UINT16 current = 0;
    UINTN size = sizeof(current);
    UINT32 attr = 0;
    if (RT->GetVariable(u"BootCurrent", &GLOBAL_GUID, &attr, &size, &current) == EFI_SUCCESS && size == 2)
        return current;
    return -1;
}

static void menu_next(void) {
    int found = menu_entry();
    if (found < 0)
        return;
    UINT16 menu = (UINT16)found;

    UINT16 order[256];
    UINTN size = sizeof(order);
    UINT32 attr = 0;
    if (RT->GetVariable(u"BootOrder", &GLOBAL_GUID, &attr, &size, order) == EFI_SUCCESS && size >= 2
        && size % 2 == 0) {
        UINTN n = size / 2, at = n;
        for (UINTN i = 0; i < n; i++)
            if (order[i] == menu)
                at = i;
        if (at != 0) {
            UINT16 fixed[257];
            UINTN m = 0;
            fixed[m++] = menu;
            for (UINTN i = 0; i < n && m < 257; i++)
                if (order[i] != menu)
                    fixed[m++] = order[i];
            RT->SetVariable(u"BootOrder", &GLOBAL_GUID, VAR_NV_BS_RT, m * 2, fixed);
        }
    }
    RT->SetVariable(u"BootNext", &GLOBAL_GUID, VAR_NV_BS_RT, sizeof(menu), &menu);
}

EFI_STATUS EFIAPI efi_main(EFI_HANDLE image, EFI_SYSTEM_TABLE *system) {
    ST = system;
    BS = system->BootServices;
    RT = system->RuntimeServices;

    EFI_LOADED_IMAGE *self = 0;
    if (BS->HandleProtocol(image, &LOADED_IMAGE_GUID, (void **)&self) != EFI_SUCCESS || self == 0)
        return EFI_INVALID_PARAMETER;

    EFI_HANDLE windows = 0;
    EFI_STATUS status = find_windows(image, self, &windows);
    if (status != EFI_SUCCESS) {
        say(u"\r\nniixaOS: Windows' boot manager (\\EFI\\Microsoft\\Boot\\bootmgfw.efi) was not found.\r\n"
            u"Going back to the firmware, which starts the next entry of its boot order.\r\n");
        BS->Stall(5 * 1000 * 1000);
        return status;
    }
    menu_next();
    return BS->StartImage(windows, 0, 0);
}
