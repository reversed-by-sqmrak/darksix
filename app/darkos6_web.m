// web document hooks for safari, notes and cydia
// the page itself cannot follow the palette from objective-c, so these hooks
// inject a stylesheet and repaint the document view behind it

#import "darkos6.h"
#import "darkos6_hooks.h"
#import "darkos6_engine.h"

// cydia stylesheet copied verbatim from the original binary, 4457 bytes
static const char k_dk6_cydia_script[] =
    "(function(){var css='html,body,body.pinstripe{background:#161619 !important;background-color:#161619 !important;background-image:none !important;color:#ebebf0 !important;}' + 'html body panel,html body fieldset,html body .panel{background-color:#232328 !important;background-image:none !important;border-color:#3a3a42 !important;color:#ebebf0 !important;}' + 'html body fieldset>a,html body fieldset>div,html body fieldset>p,html body fieldset>label,html body fieldset>li,html body panel>div,html body panel>a{background-color:transparent !important;border-color:#383840 !important;color:#ebebf0 !important;}' + 'html body h1,html body h2,html body h3,html body h4,html body h5,html body h6,html body p,html body label,html body strong,html body b,html body em,html body span,html body font,html body big,html body small,html body li,html body td,html body th,html body dt,html body dd{color:#ebebf0 !important;text-shadow:none !important;}' + 'html body p a,html body label a,html body div>p>a{color:#6bb0ff !important;}' + 'html body fieldset a,html body fieldset a *,html body .panel a,html body .panel a *{color:#ebebf0 !important;text-shadow:none !important;}' + 'html body hr,html body fieldset hr{border-color:#383840 !important;background-color:#383840 !important;}' + 'html body pre,html body code,html body input,html body textarea,html body select,html body button{background-color:#26262c !important;color:#ebebf0 !important;border-color:#3e3e46 !important;}';function parseRGB(s){if(!s||s==='transparent')return null;var m=s.match(/rgba?\\((\\d+)\\s*,\\s*(\\d+)\\s*,\\s*(\\d+)(?:\\s*,\\s*([\\d.]+))?\\)/i);if(!m)return null;return[parseInt(m[1],10),parseInt(m[2],10),parseInt(m[3],10),m["
    "4]!==undefined?parseFloat(m[4]):1];}function fixDoc(d,w){if(!d||!d.documentElement)return;try{var h=d.head||d.documentElement;var st=d.getElementById('darkos6-cydia-style');if(!st){st=d.createElement('style');st.id='darkos6-cydia-style';}st.textContent=css;h.appendChild(st);var all=d.getElementsByTagName('*');var lim=all.length>2500?2500:all.length;for(var i=0;i<lim;i++){var el=all[i],tn=el.tagName;if(tn==='STYLE'||tn==='SCRIPT'||tn==='LINK'||tn==='META'||tn==='TITLE'||tn==='IMG'||tn==='VIDEO'||tn==='CANVAS'||tn==='SVG')continue;var cs=w.getComputedStyle(el,null);if(!cs)continue;var bg=parseRGB(cs.backgroundColor);if(bg&&bg[3]>0.08){var l=(77*bg[0]+150*bg[1]+29*bg[2])>>8;if(l>120){var tgt='#232328';if(bg[1]>bg[0]+14&&bg[1]>bg[2]+14)tgt='#1a2d21';else if(bg[0]>bg[1]+24&&bg[0]>bg[2]+24)tgt='#2d1c1e';else if(bg[2]>bg[0]+24&&bg[2]>bg[1]+10)tgt='#1a2434';else if(tn==='HTML'||tn==='BODY'||(el.parentNode===d.body&&cs.borderTopWidth==='0px'&&el.offsetHeight>280))tgt='#161619';el.style.setProperty('background-color',tgt,'important');var bi=cs.backgroundImage||'';if(bi!=='none'&&(bi.indexOf('gradient')>=0||(el.offsetWidth>80&&el.offsetHeight>28)))el.style.setProperty('background-image','none','important');}}else if(cs.backgroundImage&&cs.backgroundImage.indexOf('gradient')>=0&&el.offsetWidth>40){el.style.setProperty('background-image','none','important');}var bks=['borderTopColor','borderBottomColor','borderLeftColor','borderRightColor'];var bps=['border-top-color','border-bottom-color','border-left-color','border-right-color'];for(var k=0;k<4;k++){var bc=parseRGB(cs[bks[k]]);if(bc&&bc[3]>0.1&&((77*bc[0]+150*bc[1]+29*bc[2])>>8)>155)el.style.setProperty(bps[k],'#383840','important')"
    ";}var fg=parseRGB(cs.color);if(fg&&fg[3]>0.1){var tl=(77*fg[0]+150*fg[1]+29*fg[2])>>8;if(tl<145){if(fg[2]>fg[0]+35&&fg[2]>105)el.style.setProperty('color','#6bb0ff','important');else if(tl>=78&&Math.abs(fg[0]-fg[2])<25)el.style.setProperty('color','#b2b2bc','important');else el.style.setProperty('color','#ebebf0','important');}}if(cs.textShadow&&cs.textShadow!=='none')el.style.setProperty('text-shadow','none','important');}var frs=d.getElementsByTagName('iframe');for(var f=0;f<frs.length;f++){try{if(frs[f].contentDocument)fixDoc(frs[f].contentDocument,frs[f].contentWindow||w);}catch(e){}}}catch(e){}}fixDoc(document,window);if(!window.__darkos6CydiaInit){window.__darkos6CydiaInit=true;var tmr=0;var resweep=function(){if(tmr)clearTimeout(tmr);tmr=setTimeout(function(){fixDoc(document,window);},90);};document.addEventListener('DOMNodeInserted',resweep,false);document.addEventListener('DOMContentLoaded',function(){fixDoc(document,window);},false);setTimeout(function(){fixDoc(document,window);},200);setTimeout(function(){fixDoc(document,window);},850);}})();";

// notes stylesheet copied verbatim from the original binary, 358 bytes
static const char k_dk6_notes_script[] =
    "(function(){var d=document;if(!d||!d.documentElement)return;var s=d.getElementById('darkos6-notes-style');if(!s){s=d.createElement('style');s.id='darkos6-notes-style';(d.head||d.documentElement).appendChild(s);}s.textContent='html,body,div,p,span,font,a,li{color:#ebebf0 !important;background-color:transparent !important;text-shadow:none !important;}';})();";

// web stylesheet copied verbatim from the original binary, 902 bytes
static const char k_dk6_web_script[] =
    "(function(){var d=document;if(!d||!d.documentElement)return;if(d.getElementById('darkos6-web-style'))return;var s=d.createElement('style');s.id='darkos6-web-style';s.textContent='html,body{background-color:#161618 !important;background-image:none !important;color:#ebebf0 !important;}' + 'div,p,ul,ol,li,dl,dt,dd,table,thead,tbody,tr,td,th,section,article,header,footer,nav,aside,main,form,fieldset,h1,h2,h3,h4,h5,h6,span,label,blockquote,pre,code,.panel{color:#ebebf0 !important;border-color:#36363c !important;text-shadow:none !important;}' + 'body>div,section,article,header,footer,nav,aside,main,table,tr,td{background-color:transparent !important;}' + 'ul,ol,li,fieldset,pre,code,input,textarea,select,button,.panel{background-color:#222226 !important;color:#ebebf0 !important;border-color:#3a3a40 !important;}' + 'a,a *{color:#5ca0f2 !important;}';(d.head||d.documentElement).appendChild(s);})();";

static BOOL dk6_web_theme_active(void)
{
    if (!darkos6_theme_enabled() || darkos6_is_springboard)
        return NO;
    return darkos6_is_safari || darkos6_is_notes || darkos6_is_cydia ? YES : NO;
}

static BOOL dk6_web_color_is_light(UIColor *color)
{
    if (color == nil)
        return NO;

    CGColorRef cg = [color CGColor];
    if (cg == NULL || CGColorGetPattern(cg) != NULL)
        return NO;

    size_t count = CGColorGetNumberOfComponents(cg);
    const CGFloat *components = CGColorGetComponents(cg);
    if (components == NULL || count < 2)
        return NO;

    CGFloat alpha = count >= 4 ? components[3] : components[1];
    if (alpha < 0.85f)
        return NO;
    return dk6_color_is_light(color);
}

// the three pages need different rules, the original picked by process
static void dk6_web_inject_style(id document_view)
{
    if (document_view == nil || !darkos6_theme_enabled())
        return;
    if (![document_view respondsToSelector:@selector(stringByEvaluatingJavaScriptFromString:)])
        return;

    const char *source;
    if (darkos6_is_cydia)
        source = k_dk6_cydia_script;
    else if (darkos6_is_notes)
        source = k_dk6_notes_script;
    else
        source = k_dk6_web_script;

    NSString *script = [NSString stringWithUTF8String:source];
    if (script == nil)
        return;
    [document_view stringByEvaluatingJavaScriptFromString:script];
}

static void dk6_web_document_set_background_color(id self, SEL _cmd, UIColor *color);
static void dk6_web_document_did_move_to_window(id self, SEL _cmd);
static void dk6_web_document_did_commit_load(id self, SEL _cmd, id web_view, id frame);
static void dk6_web_document_did_finish_load(id self, SEL _cmd, id web_view, id frame);
static void dk6_web_document_set_text(id self, SEL _cmd, NSString *text);

static void (*tx_84)(id, SEL, UIColor *);
static void (*tx_85)(id, SEL);
static void (*tx_86)(id, SEL, id, id);
static void (*tx_87)(id, SEL, id, id);
static void (*tx_88)(id, SEL, NSString *);

static void dk6_web_document_set_background_color(id self, SEL _cmd, UIColor *color)
{
    // cydia draws its package pages on white and needs every light fill gone
    if (dk6_web_theme_active() && darkos6_is_cydia
        && (color == nil || dk6_web_color_is_light(color))) {
        tx_84(self, _cmd, darkos6_color_panel());
        return;
    }
    tx_84(self, _cmd, color);
}

static void dk6_web_document_did_move_to_window(id self, SEL _cmd)
{
    tx_85(self, _cmd);

    if (!dk6_web_theme_active() || [self window] == nil)
        return;

    if (darkos6_is_cydia) {
        tx_84(self, @selector(setBackgroundColor:), darkos6_color_panel());
        [self setOpaque:NO];
    }
    dk6_web_inject_style(self);
}

static void dk6_web_document_did_commit_load(id self, SEL _cmd, id web_view, id frame)
{
    // the frame can go away while the injected script runs its sweep
    id retained_web_view = [web_view retain];
    id retained_frame = [frame retain];

    tx_86(self, _cmd, web_view, frame);
    if (dk6_web_theme_active())
        dk6_web_inject_style(self);

    [retained_frame release];
    [retained_web_view release];
}

static void dk6_web_document_did_finish_load(id self, SEL _cmd, id web_view, id frame)
{
    id retained_web_view = [web_view retain];
    id retained_frame = [frame retain];

    tx_87(self, _cmd, web_view, frame);
    if (dk6_web_theme_active())
        dk6_web_inject_style(self);

    [retained_frame release];
    [retained_web_view release];
}

static void dk6_web_document_set_text(id self, SEL _cmd, NSString *text)
{
    NSString *retained_text = [text retain];

    tx_88(self, _cmd, text);
    if (darkos6_theme_enabled() && !darkos6_is_springboard && darkos6_is_notes)
        dk6_web_inject_style(self);

    [retained_text release];
}

const dk6_hook_t *dk6_web_hooks(size_t *count)
{
    static const dk6_hook_t hooks[] = {
        { "UIWebDocumentView", "setBackgroundColor:", (IMP)dk6_web_document_set_background_color,
          (IMP *)&tx_84 },
        { "UIWebDocumentView", "didMoveToWindow", (IMP)dk6_web_document_did_move_to_window, (IMP *)&tx_85 },
        { "UIWebDocumentView", "webView:didCommitLoadForFrame:", (IMP)dk6_web_document_did_commit_load,
          (IMP *)&tx_86 },
        { "UIWebDocumentView", "webView:didFinishLoadForFrame:", (IMP)dk6_web_document_did_finish_load,
          (IMP *)&tx_87 },
        { "UIWebDocumentView", "setText:", (IMP)dk6_web_document_set_text, (IMP *)&tx_88 },
    };

    if (count != NULL)
        *count = sizeof(hooks) / sizeof(hooks[0]);
    return hooks;
}
