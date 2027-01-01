// Simulation-only Win32 terminal. No movement, collision, timing or score logic.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <string.h>
extern "C" __declspec(dllexport) int snake_sound(int code);
// XSim links the DPI archive without gdi32. Resolve drawing functions on demand.
#define GDI_PROC(fn) static decltype(&::fn) draw_##fn
#define GDI_LIST(F) F(CreateSolidBrush); F(DeleteObject); F(CreateFontA); F(SelectObject); F(SetBkMode); F(SetTextColor); F(CreateCompatibleDC); F(CreateCompatibleBitmap); F(BitBlt); F(DeleteDC)
GDI_LIST(GDI_PROC);
static bool graphics(){
    static HMODULE gdi=LoadLibraryA("gdi32.dll");
    if(!gdi)return false;
#define BIND(fn) draw_##fn=reinterpret_cast<decltype(draw_##fn)>(GetProcAddress(gdi,#fn)); if(!draw_##fn)return false
    GDI_LIST(BIND);
    return true;
}
static HWND window;
static int queue[64],wr,rd,held[7],closed;
static int meta,rows[16],pending[32],logo[32];
static const COLORREF bg=RGB(14,24,36), mint=RGB(92,228,172), white=RGB(234,243,250);
static void box(HDC h,int x,int y,int w,int j,COLORREF color){
    RECT r={x,y,x+w,y+j};
    HBRUSH b=draw_CreateSolidBrush(color); FillRect(h,&r,b); draw_DeleteObject(b);
}
static void label(HDC h,int x,int y,int width,int size,const wchar_t* s,COLORREF color,int align=DT_LEFT){
    HFONT f=draw_CreateFontA(-size,0,0,0,600,0,0,0,DEFAULT_CHARSET,0,0,CLEARTYPE_QUALITY,0,"Segoe UI");
    HGDIOBJ old=draw_SelectObject(h,f);
    RECT r={x,y,x+width,y+size+12};
    draw_SetBkMode(h,TRANSPARENT); draw_SetTextColor(h,color);
    DrawTextW(h,s,-1,&r,align|DT_SINGLELINE|DT_VCENTER);
    draw_SelectObject(h,old); draw_DeleteObject(f);
}

static void keycap(HDC h,int x,int width,const wchar_t* key){
    box(h,x,534,width,30,RGB(54,79,96));
    box(h,x,534,width,27,RGB(34,55,72));
    label(h,x,534,width,15,key,white,DT_CENTER);
}
static void menuScreen(HDC h,int phase){
    const COLORREF gold=RGB(255,197,64);
    COLORREF palette[]={bg,gold,RGB(158,229,247),RGB(101,80,57)};
    int flight=((meta>>24)&7)==7 ? phase : 0;
    if(!flight) label(h,0,25,464,15,L"u B e e    /    A R C A D E",mint,DT_CENTER);
    for(int i=0;i<256;i++){
        int color=(logo[i/8]>>(2*(i%8)))&3;
        int wing=(color==2 && (flight&1))?10:0;
        if(color)box(h,144+i%16*11+flight*19,66+i/16*11-flight*7+wing,11,11,palette[color]);
    }
    if(flight){
        label(h,0,263,464,38,L"Bye bye!",gold,DT_CENTER);
        return;
    }
    label(h,0,231,464,18,L"GAMES",white,DT_CENTER);
    for(int i=0;i<3;i++){
        int y=280+i*59;
        box(h,54,y,356,48,i?RGB(24,40,54):gold);
        label(h,54,y+7,356,20,i?L"- - -":L"uBee Snake",i?RGB(85,109,130):bg,DT_CENTER);
    }
    label(h,0,482,464,18,L"Press   \u2191   to start",mint,DT_CENTER);
    label(h,0,556,464,16,L"made by: Yi\u011fit Kaan Bozkurt",white,DT_CENTER);
    label(h,0,519,464,14,L"Hold Esc for 5 seconds to exit",white,DT_CENTER);
    for(int y=0;y<31 && phase;y++)for(int x=0;x<24;x++){
        int d=phase*4-x-(y*7%5);
        if(d>0)box(h,x*20,y*20,20,20,d>4?bg:RGB(28,220-d*36,174-d*23));
    }
}
static void paint(HDC out){
    HDC h=draw_CreateCompatibleDC(out);
    HBITMAP bitmap=draw_CreateCompatibleBitmap(out,464,616);
    HGDIOBJ previous=draw_SelectObject(h,bitmap);
    box(h,0,0,464,616,bg);
    int scene=(meta>>24)&7;
    if(scene==5 || scene==6 || (scene==7 && (meta&255))) menuScreen(h,meta&255);
    else if(scene!=7){
    label(h,24,12,245,28,L"uBee   /   SNAKE",white);
    wchar_t score[32]; swprintf(score,32,L"SCORE   %03d",(meta>>16)&255);
    label(h,265,17,175,19,score,mint,DT_RIGHT);
    int state=(meta>>24)&7;
    const wchar_t* titles[]={
        L"Press an arrow key to start",
        L"Playing   /   Hold Esc for 5s for menu",
        L"Paused   /   Esc to resume   /   Hold Esc 5s for menu",
        L"Game over   /   R to restart   /   Hold Esc 5s for menu",
        L"You win!   /   R to restart   /   Hold Esc 5s for menu"
    };
    label(h,24,51,416,15,state<5?titles[state]:L"",state==3?RGB(255,146,118):mint);
    for(int i=0;i<256;i++){
        int x=24+26*(i%16),y=92+26*(i/16);
        box(h,x,y,24,24,RGB(27,43,59));
        int line=rows[i/16];
        if(line&(1<<26) && ((line>>22)&15)==i%16){
            box(h,x,y,24,24,RGB(150,83,224));
            wchar_t prize[4]; swprintf(prize,4,L"x%d",(line>>20)&3);
            label(h,x,y-2,24,14,prize,white,DT_CENTER);
        }
        else if(rows[i/16]&(1<<(i%16))) box(h,x,y,24,24,i==((meta>>8)&255)?white:mint);
        else if(i==(meta&255) && state!=4) box(h,x+4,y+4,16,16,RGB(255,130,92));
    }
    keycap(h,58,56,L"Esc");
    keycap(h,367,32,L"R");
    for(int i=0;i<4;i++){
        int x=168+33*i;
        keycap(h,x,29,L"");
        int dx[]={-1,0,0,1},dy[]={0,-1,1,0};
        for(int j=-6;j<=6;j++){
            box(h,x+13+j*dx[i],546+j*dy[i],3,3,mint);
            if(j>=0)for(int k=-1;k<=1;k+=2)
                box(h,x+13+j*dx[i]+k*(6-j)*dy[i],546+j*dy[i]+k*(6-j)*dx[i],3,3,mint);
        }
    }
    label(h,4,568,164,14,state==2?L"Resume":L"Pause",mint,DT_CENTER);
    label(h,152,568,160,14,L"Move",mint,DT_CENTER);
    label(h,302,568,162,14,L"Restart",mint,DT_CENTER);
    }
    draw_BitBlt(out,0,0,464,616,h,0,0,SRCCOPY);
    draw_SelectObject(h,previous); draw_DeleteObject(bitmap); draw_DeleteDC(h);
}
static void change(int k,int down){
    if(held[k]==down || ((wr+1)&63)==rd) return;
    held[k]=down; queue[wr]=down?k:-k; wr=(wr+1)&63;
}
static LRESULT CALLBACK proc(HWND w,UINT msg,WPARAM k,LPARAM l){
    if(msg==WM_CLOSE){closed=1;return 0;}
    if(msg==WM_PAINT){PAINTSTRUCT p; HDC h=BeginPaint(w,&p); paint(h); EndPaint(w,&p); return 0;}
    if(msg==WM_KILLFOCUS) for(int i=1;i<=6;i++)change(i,0);
    if(msg==WM_KEYDOWN || msg==WM_KEYUP){
        int keys[]={0,VK_UP,VK_DOWN,VK_LEFT,VK_RIGHT,VK_ESCAPE,'R'};
        for(int i=1;i<=6;i++) if(k==keys[i])change(i,msg==WM_KEYDOWN);
        return 0;
    }
    return DefWindowProcA(w,msg,k,l);
}
extern "C" __declspec(dllexport) int snake_poll(){
    if(!window){
        if(!graphics())return 99;
        WNDCLASSA wc={};
        wc.lpfnWndProc=proc; wc.hInstance=GetModuleHandleA(NULL);
        wc.lpszClassName="uBeeSnakeXSim"; wc.hCursor=LoadCursor(NULL,IDC_ARROW);
        RegisterClassA(&wc);
        RECT rect={0,0,464,616};
        DWORD style=WS_CAPTION|WS_SYSMENU|WS_MINIMIZEBOX;
        AdjustWindowRect(&rect,style,FALSE);
        window=CreateWindowA(wc.lpszClassName,"uBee Snake | XSim",style,CW_USEDEFAULT,CW_USEDEFAULT,
                  rect.right-rect.left,rect.bottom-rect.top,NULL,NULL,wc.hInstance,NULL);
        if(!window){printf("Window error %lu\n",GetLastError());return 99;}
        ShowWindow(window,SW_SHOW); UpdateWindow(window);
    }
    MSG msg;
    while(PeekMessage(&msg,window,0,0,PM_REMOVE)){TranslateMessage(&msg);DispatchMessage(&msg);}
    if(closed)return 99;
    if(rd==wr)return 0;
    int e=queue[rd]; rd=(rd+1)&63; return e;
}
extern "C" __declspec(dllexport) void snake_frame(int info,int row,int mask){
    pending[row]=mask;
    bool splash=((info>>24)&7)>=5;
    if(row==(splash?31:15)){
        meta=info;
        if(((info>>24)&7)==7 && !(info&255))closed=1;
        if(splash) memcpy(logo,pending,sizeof logo); else memcpy(rows,pending,sizeof rows);
        if(window){InvalidateRect(window,NULL,FALSE); UpdateWindow(window);}
    }
}
extern "C" __declspec(dllexport) void snake_close(){
    snake_sound(-1);
    if(window)DestroyWindow(window);
    window=NULL;closed=wr=rd=0;
    for(int i=1;i<=6;i++)held[i]=0;
}
// Explicit GUI regression only. Messages target this simulation's own window.
extern "C" __declspec(dllexport) int snake_window_check(int stage){
    static DWORD start;
    if(!window || !IsWindowVisible(window))return 0;
    UpdateWindow(window);
    if(stage==0) start=GetTickCount();
    if(stage==1){
        printf("Three steps + start: %lu ms\n",GetTickCount()-start);
        if(((meta>>16)&255)!=1 || (rows[8]&65535)!=0x780)return 0;
    }
    if(stage==2)return ((meta>>24)&7)==2 && PostMessage(window,WM_CLOSE,0,0);
    int k=stage?VK_ESCAPE:VK_UP;
    return PostMessage(window,WM_KEYDOWN,k,0) && PostMessage(window,WM_KEYUP,k,0);
}


// Decode the pulse width from the single speaker pin.
#include <mmsystem.h>
extern "C" __declspec(dllexport) int snake_sound(int pin){
    static HMODULE dll=LoadLibraryA("winmm.dll");
#define AUDIO_FN(fn) static decltype(&::fn) fn##Ptr=reinterpret_cast<decltype(&::fn)>(GetProcAddress(dll,#fn))
    AUDIO_FN(waveOutOpen);
    AUDIO_FN(waveOutPrepareHeader);
    AUDIO_FN(waveOutUnprepareHeader);
    AUDIO_FN(waveOutWrite);
    AUDIO_FN(waveOutReset);
    AUDIO_FN(waveOutClose);
    static HWAVEOUT device;
    static WAVEHDR block[6]={};
    static short pcm[6][2400];
    static int slot,count,failed;
    static short previous;
    static double rate=2900,phase;
    static LARGE_INTEGER start,frequency;
    if(failed)return 0;
    if(pin<0){
        if(device){
            waveOutResetPtr(device);
            for(auto &h:block) if(h.dwFlags&WHDR_PREPARED)
                waveOutUnprepareHeaderPtr(device,&h,sizeof h);
            waveOutClosePtr(device);
            device=NULL;
        }
        count=slot=previous=0;
        rate=2900;
        phase=0;
        return 1;
    }
    if(!device){
        WAVEFORMATEX fmt={WAVE_FORMAT_PCM,1,8000,16000,2,16,0};
        if(!dll || !waveOutOpenPtr || !waveOutWritePtr || !waveOutPrepareHeaderPtr ||
           !waveOutUnprepareHeaderPtr || !waveOutResetPtr || !waveOutClosePtr ||
           waveOutOpenPtr(&device,WAVE_MAPPER,&fmt,0,0,CALLBACK_NULL)){
            printf("Audio device unavailable\n"); failed=1; return 0;
        }
        QueryPerformanceFrequency(&frequency);
        QueryPerformanceCounter(&start);
    }
    // Half duty is silence. Use small blocks for prompt effects.
    static short samples[128];
    samples[count++]=(pin-128)*156;
    if(count<128)return 1;
    count=0;
    WAVEHDR &h=block[slot];
    // Backpressure preserves every sample when simulation runs ahead.
    while(h.dwFlags&WHDR_INQUEUE) Sleep(1);
    if(h.dwFlags&WHDR_PREPARED)waveOutUnprepareHeaderPtr(device,&h,sizeof h);
    LARGE_INTEGER now;
    QueryPerformanceCounter(&now);
    double elapsed=double(now.QuadPart-start.QuadPart)/frequency.QuadPart;
    start=now;
    int queued=0;
    for(auto &entry:block) if(entry.dwFlags&WHDR_INQUEUE) queued++;
    if(elapsed>0.01 && elapsed<0.2 && queued<4){
        double measured=128.0/elapsed;
        if(measured>3200) measured=3200;
        if(measured<900) measured=900;
        rate+=(measured-rate)*0.01;
    }
    // Keep a small reserve to cover scheduler jitter.
    double playback=rate;
    int n=0;
    while(phase<128){
        int i=(int)phase;
        int left=i?samples[i-1]:previous;
        pcm[slot][n++]=(short)(left+(samples[i]-left)*(phase-i));
        phase+=playback/8000.0;
    }
    previous=samples[127];
    phase-=128;
    memset(&h,0,sizeof h);
    h.lpData=(LPSTR)pcm[slot]; h.dwBufferLength=n*2;
    if(waveOutPrepareHeaderPtr(device,&h,sizeof h)||waveOutWritePtr(device,&h,sizeof h)){
        printf("Audio stream error\n"); return 0;
    }
    slot=(slot+1)%6;
    return 1;
}


