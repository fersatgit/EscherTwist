MAX_THREADS = 256

format PE64 GUI 4.0 DLL as '8bf'
entry DllEntryPoint
include 'encoding\win1251.inc'
include 'win64w.inc'

prologue@proc equ static_rsp_prologue
epilogue@proc equ static_rsp_epilogue
close@proc equ static_rsp_close

section '.rsrc' readable writeable executable

include 'Photoshop.inc'
include '../Resources.inc'
include '../Imports.inc'

data export
  export 0,FilterEntry,'S'
end data

data fixups
end data

proc DllEntryPoint hinstDLL,fdwReason,lpvReserved
  invoke GetSystemInfo,SysInfo
  mov    eax,TRUE
  ret
endp

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;;All filter logic here
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;Here interactive demo for Shadertoy.com
;void mainImage(out vec4 fragColor,in vec2 fragCoord)
;{
;    const float Rcp2PI=0.159154943091895;
;    vec2 coords=fragCoord/iResolution.xy*2.0-1.0;
;    coords.x*=iResolution.x/iResolution.y;
;    float Scale=log(iMouse.x/iResolution.x);
;    float Depth=iMouse.y/iResolution.y*Scale;
;    float Scale2=Scale*Rcp2PI;
;    vec2 p=vec2(log(length(coords)),atan(coords.y,coords.x));
;    p=vec2(p.x-Scale2*p.y+Depth,p.y+Scale2*p.x);
;    vec2 q=vec2(cos(p.y),sin(p.y));
;    vec2 l=(p.x+log(abs(q)))/Scale;
;    fragColor = texture(iChannel0,sign(q)*exp((l-floor(min(l.x,l.y)))*Scale)*0.5+0.5);
;}
proc DrosteThread lParam ;lParam - thread index in Threads array
  mov      rbx,rcx
  mov      eax,[ChunkSize]
  mov      ecx,[ThreadCount]
  sub      ecx,2
  sub      ecx,ebx
  sar      ecx,31
  and      ecx,[TailSize]
  add      ecx,eax

  mul      ebx
  lea      edi,[eax*4]
  shl      eax,3
  mov      rsi,[Input]
  add      rdi,[Output]
  add      rax,[LogMap]

  cvtpi2ps xmm4,qword[Width]
  subps    xmm4,dqword[one]
  psubd    xmm4,dqword[exp_05] ;size=(vec2(Width,Height)-1)*0.5

  movss    xmm7,[Scale]
  pshufd   xmm5,xmm7,0
  mulss    xmm7,[rcp2PI]       ;Scale2=Scale/(2*PI)
  mov      edx,[Width-2]
  mov      dx,1
  movd     xmm6,edx
  shufps   xmm7,xmm7,0

  @@:;p=vec2(LogMap[ChunkStart+i].x-Scale2*LogMap[ChunkStart+i].y+Depth,LogMap[ChunkStart+i].y+Scale2*LogMap[ChunkStart+i].x)
    movq      xmm0,[rax+rcx*8-8]
    pshufd    xmm1,xmm0,1
    mulps     xmm1,xmm7
    addsubps  xmm0,xmm1
    addss     xmm0,[Depth]
    movq      [rsp-8],xmm0

    ;q=vec2(cos(p.y),sin(p.y))
    fld       dword[rsp-4]
    fsincos
    fstp      dword[rsp-8]
    fstp      dword[rsp-4]

    ;l=log(abs(q))
    ;from http://jrfonseca.blogspot.com/2008/09/fast-sse2-pow-tables-or-polynomials.html
    movq      xmm1,[rsp-8]
    pand      xmm1,dqword[abs_mask]
    movaps    xmm2,xmm1

    pand      xmm1,dqword[exp_mask]
    pand      xmm2,dqword[mant_mask]
    psrld     xmm1,23
    por       xmm2,dqword[one]
    psubd     xmm1,dqword[i127]
    cvtdq2ps  xmm1,xmm1

    movups    xmm3,dqword[c3]
    mulps     xmm3,xmm2
    addps     xmm3,dqword[c2]
    mulps     xmm3,xmm2
    addps     xmm3,dqword[c1]
    mulps     xmm3,xmm2
    addps     xmm3,dqword[c0]

    subps     xmm2,dqword[one]
    mulps     xmm2,xmm3
    addps     xmm1,xmm2
    mulps     xmm1,dqword[ln2]

    ;l=(vec2(p.x)+l)/Scale
    shufps    xmm0,xmm0,0
    addps     xmm0,xmm1
    divps     xmm0,xmm5

    ;l=(l-floor(min(l.x,l.y)))*Scale
    roundps   xmm1,xmm0,1
    pshufd    xmm2,xmm1,1
    minps     xmm1,xmm2
    subps     xmm0,xmm1
    mulps     xmm0,xmm5

    ;l=exp(l)
    ;from https://stackoverflow.com/questions/47025373/fastest-implementation-of-the-natural-exponential-function-using-sse
    movaps    xmm2,dqword[exp_mask2]
    movaps    xmm3,xmm2
    mulps     xmm0,dqword[exp_magic]
    cvtps2dq  xmm0,xmm0
    paddd     xmm2,xmm0
    psubd     xmm3,xmm0
    divps     xmm2,xmm3

    ;l=sign(q)*l*size+size
    movq      xmm1,[rsp-8]
    andps     xmm1,dqword[sign_mask]
    xorps     xmm2,xmm1
    mulps     xmm2,xmm4
    addps     xmm2,xmm4

    ;Input[ChunkStart+i]:=Output[round[l.y)*Width+round(l.x)]
    cvtps2dq  xmm2,xmm2
    packssdw  xmm2,xmm2
    pmaddwd   xmm2,xmm6
    movd      edx,xmm2

    dec       ecx
    mov       edx,[rsi+rdx*4]
    mov       [rdi+rcx*4],edx
  jne @b

  invoke InvalidateRect,[MainWnd],0,0
  mov    [Threads+rbx*8],0
  ret
endp

proc DialogProc uses rbx rdi rsi,wnd,msg,wParam,lParam
  xor eax,eax
  cmp edx,WM_PAINT
  je  .WM_PAINT
  cmp edx,WM_HSCROLL
  je  .WM_HSCROLL
  cmp edx,WM_COMMAND
  je .WM_COMMAND
  cmp edx,WM_SIZE
  je .WM_SIZE
  cmp edx,WM_INITDIALOG
  je .WM_INITDIALOG
  cmp edx,WM_CLOSE
  je .WM_CLOSE
  ret
        .WM_HSCROLL:invoke SendMessageW,[ScaleTrackBar],TBM_GETPOS,0,0
                    mov    [lParam],rax
                    invoke SendMessageW,[DepthTrackBar],TBM_GETPOS,0,0
                    fldln2
                    fild   dword[lParam]
                    fmul   [rcp512]    ;fscale faster than fmul, but bigger
                    fyl2x
                    mov    [rsp-4],eax
                    fild   dword[rsp-4]
                    fmul   [rcp256]    ;fscale faster than fmul, but bigger
                    fmul   st0,st1
                    fstp   [Depth]
                    fstp   [Scale]
                    invoke WaitForMultipleObjects,[ThreadCount],Threads,1,-1
                    mov    ebx,[ThreadCount]
                    @@:dec    ebx
                       invoke CreateThread,0,0,DrosteThread,ebx,0,0
                       test   ebx,ebx
                    jne @b
                    ret
        .WM_COMMAND:cmp r8d,(BN_CLICKED shl 16)+3
                    jne @f
                      invoke EndDialog,rcx,1
                    @@:
                    ret
     .WM_INITDIALOG:mov       rbx,rcx
                    mov       [MainWnd],rcx
                    invoke    GetDC,rcx
                    mov       [DC],rax
                    invoke    SetStretchBltMode,rax,HALFTONE
                    invoke    GetDlgItem,rbx,1
                    mov       [ScaleTrackBar],rax
                    invoke    SendMessageW,rax,TBM_SETRANGE,0,256 shl 16+1
                    invoke    SendMessageW,[ScaleTrackBar],TBM_SETPOS,0,64
                    invoke    GetDlgItem,rbx,2
                    mov       [DepthTrackBar],rax
                    invoke    SendMessageW,rax,TBM_SETRANGE,0,256 shl 16+1
                    invoke    SendMessageW,[DepthTrackBar],TBM_SETPOS,0,128
                    invoke    GetDlgItem,rbx,3
                    mov       [OkButton],rax
                    stdcall   DialogProc,rbx,WM_HSCROLL,0,0
                    mov       rcx,rbx
           .WM_SIZE:mov       rbx,rcx
                    invoke    GetClientRect,rcx,ClientRect
                    mov       edi,[ClientRect.right]
                    mov       esi,[ClientRect.bottom]
                    sub       edi,70
                    sub       esi,25
                    shr       edi,1
                    invoke    MoveWindow,[ScaleTrackBar],0,esi,edi,25,1
                    invoke    MoveWindow,[OkButton],edi,esi,70,25,1
                    lea       rdx,[rdi+70]
                    invoke    MoveWindow,[DepthTrackBar],rdx,esi,edi,25,1
                    movd      xmm0,[ClientRect.right]
                    pinsrd    xmm0,esi,1
                    cvtpi2ps  xmm2,qword[Width]
                    cvtdq2ps  xmm0,xmm0
                    divps     xmm0,xmm2
                    pshufd    xmm1,xmm0,1
                    minps     xmm0,xmm1
                    mulps     xmm0,xmm2
                    cvttps2dq xmm0,xmm0
                    movq      qword[PreviewRect.right],xmm0
                    mov       eax,[ClientRect.right]
                    sub       esi,[PreviewRect.bottom]
                    sub       eax,[PreviewRect.right]
                    shr       esi,1
                    shr       eax,1
                    mov       [PreviewRect.top],esi
                    mov       [PreviewRect.left],eax
                    mov       rcx,rbx
          .WM_PAINT:mov       rbx,[DC]
                    mov       rdi,rcx
                    invoke    BitBlt,rbx,0,0,[ClientRect.right],[PreviewRect.top],0,0,rbx,BLACKNESS
                    invoke    BitBlt,rbx,0,[PreviewRect.top],[PreviewRect.left],[PreviewRect.bottom],0,0,rbx,BLACKNESS
                    mov       edx,[PreviewRect.left]
                    add       edx,[PreviewRect.right]
                    invoke    BitBlt,rbx,rdx,[PreviewRect.top],[PreviewRect.left],[PreviewRect.bottom],0,0,rbx,BLACKNESS
                    mov       r8d,[PreviewRect.top]
                    add       r8d,[PreviewRect.bottom]
                    invoke    BitBlt,rbx,0,r8,[ClientRect.right],[PreviewRect.top],0,0,rbx,BLACKNESS
                    invoke    StretchDIBits,rbx,[PreviewRect.left],[PreviewRect.top],[PreviewRect.right],[PreviewRect.bottom],0,0,[Width],[Height],[Output],bmi,0,SRCCOPY
                    invoke    ValidateRect,rdi,0
                    mov       eax,1
                    ret
          .WM_CLOSE:invoke EndDialog,rcx,0
                    ret
endp

proc FilterEntry uses rbx rsi rdi rbp,selector,FilterRecordPtr,data,result
  mov     rbp,rdx     ;FilterRecordPtr
  mov     word[r9],0  ;result=0
  mov     [result],r9
  jmp     [.jmptable+rcx*8]
  align 8
  .jmptable dq .filterSelectorAbout,.filterSelectorParameters,.filterSelectorPrepare,.filterSelectorStart,.filterSelectorContinue,.filterSelectorFinish
       .filterSelectorStart:mov     rdx,[rbp+FilterRecord.platformData]
                            mov     rdx,[rdx]
                            mov     [HostWnd],rdx

                            movd    xmm0,[rbp+FilterRecord.wholeSize]
                            pshuflw xmm0,xmm0,11001101b
                            movq    qword[Width],xmm0
                            movq    qword[bmi.biWidth],xmm0
                            neg     [bmi.biHeight]

                            mov     eax,[Width]
                            mul     [Height]
                            mov     [bmi.biSizeImage],eax
                            mov     ecx,[SysInfo.dwNumberOfProcessors]
                            mov     edx,MAX_THREADS
                            cmp     ecx,edx
                            cmova   ecx,edx
                            cmp     ecx,eax
                            cmova   ecx,eax
                            mov     [ThreadCount],ecx

                            lea     ebx,[eax*4]
                            cdq
                            div     ecx
                            mov     [ChunkSize],eax
                            mov     [TailSize],edx

                            invoke  VirtualAlloc,0,rbx,MEM_COMMIT,PAGE_READWRITE
                            test    rax,rax
                            je .err
                            mov     [Input],rax
                            invoke  VirtualAlloc,0,rbx,MEM_COMMIT,PAGE_READWRITE
                            test    rax,rax
                            je .err
                            mov     [Output],rax
                            add     ebx,ebx
                            invoke  VirtualAlloc,0,rbx,MEM_COMMIT,PAGE_READWRITE
                            test    rax,rax
                            je .err

  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ;;Complex logarithm precalculation
  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
                            mov     [LogMap],rax
                            fild    [Width]
                            fadd    st0,st0
                            fild    [Height]
                            fmul    st0,st0
                            fdivp                               ;ystep=(Width+Width)/(Height*Height)
                            fld1
                            fadd    st0,st0
                            fidiv   [Width]                      ;xstep=2/Width
                            fld1                                ;y=1
                            mov     edx,[bmi.biSizeImage]
                            .Row:fld1                           ;x=1
                                 mov ecx,[Width]
                                 .Col:fldln2
                                      fld    st2                ;y
                                      fmul   st0,st0
                                      fld    st2                ;x
                                      fmul   st0,st0
                                      faddp
                                      fsqrt
                                      fyl2x
                                      fstp   dword[rax+rdx*8-8] ;LogMap[i].x=ln(sqrt(x*x+y*y))
                                      fld    st1                ;y
                                      fld    st1                ;x
                                      fpatan
                                      fstp   dword[rax+rdx*8-4] ;LogMap[i].x=atan2(x,y)
                                      fsub   st0,st2            ;x=x-xstep
                                      dec    edx
                                 loop .Col
                                 fstp   st0
                                 fsub   st0,st2                 ;y=y-ystep
                                 test   edx,edx
                            jne .Row

                            movzx   eax,[rbp+FilterRecord.planes]
                            dec     eax
                            shl     eax,16
                            movd    xmm0,[rbp+FilterRecord.wholeSize]
                            pxor    xmm1,xmm1
                            pshuflw xmm0,xmm0,01001111b
                            mov     dword[rbp+FilterRecord.inLoPlane],eax
                            mov     dword[rbp+FilterRecord.outLoPlane],eax
                            movq    [rbp+FilterRecord.inRect],xmm0
                            movq    [rbp+FilterRecord.outRect],xmm0
                            movq    [rbp+FilterRecord.maskRect],xmm1
                            call    [rbp+FilterRecord.advanceState]

  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ;;Converting input data to a 4-byte form (without color space conversion)
  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
                            mov     ecx,[bmi.biSizeImage]
                            mov     rsi,[rbp+FilterRecord.inData]
                            mov     rdi,[Input]
                            movzx   edx,[rbp+FilterRecord.planes]
                            @@:mov   eax,[rsi]
                               add   rsi,rdx
                               bswap eax
                               ror   eax,8
                               stosd
                            loop @b
  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ;;Show filter dialog box
  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
                            invoke  DialogBoxIndirectParamW,0,MainDlg,[HostWnd],DialogProc,0
                            test    eax,eax
                            je .skip
  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ;;If "Ok" button pressed - convert output data from 4-byte form to source form (without color space conversion)
  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
                              mov   ecx,[bmi.biSizeImage]
                              mov   rsi,[Output]
                              mov   rdi,[rbp+FilterRecord.outData]
                              movzx edx,[rbp+FilterRecord.planes]
                              @@:lodsd
                                 bswap eax
                                 ror   eax,8
                                 mov   [rdi],eax
                                 add   rdi,rdx
                              loop @b
                            .skip:

                            jmp @f
                              .err:
                              invoke MessageBoxW,[HostWnd],errNoMem,0,0
                              mov    rax,[result]
                              mov    word[rax],1
                            @@:
                            invoke  DeleteDC,[DC]
                            invoke  VirtualFree,[Input],0,MEM_RELEASE
                            invoke  VirtualFree,[Output],0,MEM_RELEASE
                            invoke  VirtualFree,[LogMap],0,MEM_RELEASE
                            xor     eax,eax
                            mov     [rbp+FilterRecord.inRect],rax
                            mov     [rbp+FilterRecord.outRect],rax
                            mov     [rbp+FilterRecord.maskRect],rax
       .filterSelectorAbout:
  .filterSelectorParameters:
    .filterSelectorContinue:ret
     .filterSelectorPrepare:mov  eax,1
                            cpuid
                            and  ecx,000000010000000001000000001b ;SSE4.1,SSSE3,SSE3
                            and  edx,110000000001000000000000001b ;SSE,SSE2,CMOV,FPU
                            mov  rax,[rbp+FilterRecord.platformData]
                            add  dl,dl
                            or   ecx,edx
                            cmp  ecx,110000010001000001000000011b
                            je .filterSelectorFinish
                              invoke MessageBoxW,qword[rax],errCPUNotSupported,0,0
                              mov    rax,[result]
                              mov    word[rax],1
      .filterSelectorFinish:ret
endp

align 16
ClientRect         RECT
PreviewRect        RECT
Width              rd 1
Height             rd 1
Scale              rd 1
Depth              rd 1
Input              rq 1
Output             rq 1
LogMap             rq 1
DC                 rq 1
MainWnd            rq 1
HostWnd            rq 1
ScaleTrackBar      rq 1
DepthTrackBar      rq 1
OkButton           rq 1
ChunkSize          rd 1
TailSize           rd 1
ThreadCount        rd 1
SysInfo            SYSTEM_INFO
Threads            rq MAX_THREADS