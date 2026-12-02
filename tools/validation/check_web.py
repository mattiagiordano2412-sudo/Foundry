"""Reproduce the desktop and emulated touch WebGL smoke checks.

Requires Playwright, Pillow and a locally served debug Web preset.
"""
import argparse
from io import BytesIO
from pathlib import Path
from PIL import Image
from playwright.sync_api import sync_playwright

parser=argparse.ArgumentParser()
parser.add_argument("url")
parser.add_argument("--chromium")
parser.add_argument("--combat-lab",action="store_true")
parser.add_argument("--enemy-ai",action="store_true")
parser.add_argument("--output",type=Path,default=Path("/tmp/alpha-web-check"))
config=parser.parse_args()
config.output.mkdir(parents=True,exist_ok=True)
VIEW={"width":1280,"height":720}

def ready(page):
    errors=[]
    page.on("pageerror",lambda exception:errors.append(str(exception)))
    page.goto(config.url,wait_until="load",timeout=30000)
    page.wait_for_function("!document.getElementById('status')",timeout=60000)
    page.wait_for_function("document.querySelector('canvas').width > 800",timeout=20000)
    assert not errors,errors

def capture(page):
    return Image.open(BytesIO(page.screenshot(timeout=55000))).convert("RGB")

def pad(point,index):
    return {"x":point[0],"y":point[1],"id":index,"radiusX":4,"radiusY":4,"force":1}

def gui_click(page,x,y):
    # The WebGL canvas translates these events on render frames. Give the
    # pointer move and each button edge time to reach low-power renderers.
    page.mouse.move(x,y)
    page.wait_for_timeout(320)
    page.mouse.down()
    page.wait_for_timeout(110)
    page.mouse.up()

with sync_playwright() as browser_provider:
    browser=browser_provider.chromium.launch(executable_path=config.chromium,headless=True,
        args=["--no-sandbox","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
    desktop=browser.new_page(viewport=VIEW)
    ready(desktop)
    desktop.mouse.click(645,350)
    desktop.keyboard.press("F1")
    desktop.wait_for_timeout(800)
    admin=capture(desktop)
    admin.save(config.output/"desktop-admin.png")
    assert max(admin.getpixel((903,122)))<90,"Admin panel was not visible"
    desktop.mouse.click(933,174)
    desktop.wait_for_timeout(500)
    spawned=capture(desktop)
    assert admin.crop((892,130,1035,147)).tobytes()!=spawned.crop((892,130,1035,147)).tobytes(), "Spawn count did not change"
    print("PASS Chromium WebGL start, F1 admin and click to spawn")
    if config.combat_lab:
        assert "Alpha 0." in desktop.title()
        desktop.mouse.click(1007,326)
        desktop.wait_for_timeout(1800)
        lab=capture(desktop)
        lab.save(config.output/"combat-lab.png")
        assert max(lab.getpixel((34,37)))<105,"Combat Animation Lab did not open"
        assert not desktop.evaluate("!!document.pointerLockElement"),"Combat Lab still captures the mouse"
        desktop.mouse.click(280,280)
        desktop.mouse.click(154,143)
        desktop.wait_for_timeout(950)
        replay=capture(desktop)
        replay.save(config.output/"combat-lab-replay.png")
        assert replay.crop((36,382,330,430)).tobytes()!=lab.crop((36,382,330,430)).tobytes(), "Lab playback did not change status"
        print("PASS Chromium Combat Animation Lab entry and replay")
    desktop.close()
    if config.enemy_ai:
        ai_page=browser.new_page(viewport=VIEW)
        ready(ai_page)
        ai_page.wait_for_timeout(1000)
        ai_page.keyboard.press("F1")
        ai_page.wait_for_timeout(1500)
        gui_click(ai_page,1182,328)
        ai_page.wait_for_timeout(1100)
        options=capture(ai_page)
        options.save(config.output/"ai-admin.png")
        assert max(options.getpixel((818,110)))<105,"AI admin panel stayed off-screen"
        gui_click(ai_page,1170,358)
        ai_page.wait_for_timeout(1100)
        rivals=capture(ai_page)
        rivals.save(config.output/"ai-rivals.png")
        assert options.crop((39,48,201,64)).tobytes()!=rivals.crop((39,48,201,64)).tobytes(), "Rival spawn did not update the count"
        gui_click(ai_page,1020,401)
        ai_page.wait_for_timeout(1850)
        lab=capture(ai_page)
        lab.save(config.output/"damage-lab.png")
        assert max(lab.getpixel((31,37)))<105,"Damage & Reaction Lab did not open"
        assert not ai_page.evaluate("!!document.pointerLockElement"),"Damage Lab still captures the mouse"
        print("PASS Chromium AI admin, rival spawn and Damage & Reaction Lab")
        ai_page.close()
    mobile=browser.new_page(viewport=VIEW,has_touch=True,is_mobile=True,device_scale_factor=1)
    ready(mobile)
    before=capture(mobile)
    session=mobile.context.new_cdp_session(mobile)
    session.send("Input.dispatchTouchEvent",{"type":"touchStart","touchPoints":[pad((112,605),1)]})
    session.send("Input.dispatchTouchEvent",{"type":"touchMove","touchPoints":[pad((112,560),1)]})
    session.send("Input.dispatchTouchEvent",{"type":"touchStart","touchPoints":[pad((112,560),1),pad((1068,631),2)]})
    mobile.wait_for_timeout(1800)
    active=capture(mobile)
    active.save(config.output/"mobile-claws.png")
    session.send("Input.dispatchTouchEvent",{"type":"touchEnd","touchPoints":[]})
    pixel=(1040,636)
    old=before.getpixel(pixel)
    new=active.getpixel(pixel)
    assert new[0]>old[0]+15 and new[0]>new[2],"Touch claw button did not enter its active state"
    print("PASS Chromium landscape touch layer receives a claw press with another pointer on the joystick")
    browser.close()
