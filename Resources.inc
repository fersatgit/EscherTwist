data resource
  ;FASM has no support for named entries, so I make it by hand
  root@resource dd 0,%t,0,010001h
                dd 80000000h+strpipl-root@resource,80000000h+pipl-root@resource
           pipl dd 0,%t,0,000001h
                dd 80000000h+strpipl-root@resource,80000000h+$+4-root@resource
                dd 0,%t,0,10000h
                dd 0,pipldata-root@resource
  strpipl du 4,'PIPL'
  align 4

  resdata pipldata
   PIPL PIKindProperty,kFilter,\
     PINameProperty,'Escher`s twist',\
     PICategoryProperty,'tiny filters',\
     PIVersionProperty,40000h,\
     PIWin32X86CodeProperty,'S',\
     PIImageModesProperty,supportsCMYKColor+supportsRGBColor
  endres
end data

macro DLGTEMPLATEEX helpID,exStyle,style,cDlgItems,x,y,cx,cy,_menu,title,pointsize,weight,italic,charset,typeface{
  dd 0xFFFF0001,helpID,exStyle,style
  dw cDlgItems,x,y,cx,cy,_menu,0
  du title,0
  dw pointsize,weight
  db italic,charset
  du typeface,0
}

macro DLGITEMTEMPLATEEX helpID,exStyle,style,x,y,cx,cy,id,class,title{
  align 4
  dd helpID,exStyle,style
  dw x,y,cx,cy
  dd id
  if class eq 'BUTTON'
    dw 0FFFFh,80h
  else if class eq 'EDIT'
    dw 0FFFFh,81h
  else if class eq 'STATIC'
    dw 0FFFFh,82h
  else if class eq 'LISTBOX'
    dw 0FFFFh,83h
  else if class eq 'SCROLLBAR'
    dw 0FFFFh,84h
  else if class eq 'COMBOBOX'
    dw 0FFFFh,85h
  else
    du class,0
  end if
  du title,0
  dw 0
}

MainDlg: DLGTEMPLATEEX 0,0,DS_SETFONT+DS_CENTER+DS_MODALFRAME+WS_MAXIMIZEBOX+WS_MINIMIZEBOX+WS_POPUP+WS_VISIBLE+WS_CAPTION+WS_SYSMENU+WS_THICKFRAME+WS_CLIPCHILDREN,3,0,0,300,250,0,'',9,FW_NORMAL,0,0,'Tahoma'
         DLGITEMTEMPLATEEX 0,0,TBS_HORZ+WS_CHILD+WS_VISIBLE+WS_TABSTOP        ,0,0,0,0,1,'msctls_trackbar32',''
         DLGITEMTEMPLATEEX 0,0,TBS_HORZ+WS_CHILD+WS_VISIBLE+WS_TABSTOP        ,0,0,0,0,2,'msctls_trackbar32',''
         DLGITEMTEMPLATEEX 0,0,BS_DEFPUSHBUTTON+WS_CHILD+WS_VISIBLE+WS_TABSTOP,0,0,0,0,3,'BUTTON','Ok'

align 16
sign_mask          dd $80000000,$80000000,0,0
abs_mask           dd $7FFFFFFF,$7FFFFFFF,0,0
exp_magic          dd 6051101.5,6051101.5,0,0                               ;(1 shl 22)/ln(2) to get exp(x/2)
exp_mask2          dd 127 shl 23,127 shl 23,0,0
ln2                dd 0.693147180559945,0.693147180559945,0,0
exp_mask           dd $7F800000,$7F800000,0,0
mant_mask          dd $007FFFFF,$007FFFFF,0,0
one                dd 1.0,1.0,0,0
exp_05             dd 1 shl 23,1 shl 23,0,0
i127               dd 127,127,0,0
c3                 dd -0.107254423828329604454,-0.107254423828329604454,0,0 ;Logarithm approximation polinome coefficients
c2                 dd 0.688243882994381274313,0.688243882994381274313,0,0
c1                 dd -1.75647175389045657003,-1.75647175389045657003,0,0
c0                 dd 2.61761038894603480148,2.61761038894603480148,0,0
rcp2PI             dd 0.159154943091895                                     ;1/(PI*2)
rcp256             dd 0.00390625                                            ;1/256
rcp512             dd 0.001953125                                           ;1/512
errCPUNotSupported du 'Процессор не поддерживается. Требуется поддержка SSE4.1, SSSE3, SSE3, SSE2, SSE, CMOV, FPU.',0
errNoMem           du 'Недостаточно оперативной памяти',0
bmi                BITMAPINFOHEADER sizeof.BITMAPINFOHEADER,0,0,1,32