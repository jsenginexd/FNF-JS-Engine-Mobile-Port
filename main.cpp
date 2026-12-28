#include <Geode/Geode.hpp>
#include <Geode/modify/GJBaseGameLayer.hpp>
#include <Geode/modify/PlayLayer.hpp>
#include <Geode/modify/PauseLayer.hpp>
#include <Geode/ui/GeodeUI.hpp>
#include <algorithm>
#include <chrono>
#include <string>

using namespace geode::prelude;

namespace {
    struct Side {
        double lastPress = -10.0;
        double interval = 0.1;   // separacion entre tus ultimos toques
        double nextToggle = 0.0; // en tiempo del nivel
        int fast = 0;            // toques rapidos seguidos
        bool held = false;       // tu dedo
        bool active = false;
        bool output = false;     // boton que ve el juego mientras esta activo
    };

    Side g_sides[2];

    double now() {
        using namespace std::chrono;
        return duration<double>(steady_clock::now().time_since_epoch()).count();
    }

    bool flag(char const* key) {
        return Mod::get()->getSettingValue<bool>(key);
    }

    int64_t number(char const* key) {
        return Mod::get()->getSettingValue<int64_t>(key);
    }

    char const* modeOf(PlayerObject* p) {
        if (p->m_isShip) return "ship";
        if (p->m_isDart) return "wave";
        if (p->m_isBird) return "ufo";
        if (p->m_isSwing) return "swing";
        if (p->m_isBall) return "ball";
        if (p->m_isRobot) return "robot";
        if (p->m_isSpider) return "spider";
        return "cube";
    }

    bool allowed(PlayerObject* p) {
        if (!p) return false;
        return Mod::get()->getSettingValue<bool>(std::string("mode-") + modeOf(p));
    }

    double targetCps(PlayerObject* p, Side const& s) {
        if (flag("match-speed")) return std::clamp(1.0 / std::max(s.interval, 0.001), 2.0, 30.0);
        std::string mode = modeOf(p);
        if (mode == "ship" || mode == "wave" || mode == "ufo" || mode == "swing") {
            return Mod::get()->getSettingValue<int64_t>("cps-" + mode);
        }
        return number("cps-other");
    }
}

class $modify(SpamLayer, GJBaseGameLayer) {
    void handleButton(bool down, int button, bool isPlayer1) {
        // 1 = saltar. Izquierda y derecha no se tocan.
        if (button != 1 || !Mod::get()->getSettingValue<bool>("enabled")) {
            GJBaseGameLayer::handleButton(down, button, isPlayer1);
            return;
        }

        auto& s = g_sides[isPlayer1 ? 0 : 1];
        s.held = down;

        if (down) {
            double t = now();
            double gap = t - s.lastPress;
            s.lastPress = t;
            double limit = 1.0 / Mod::get()->getSettingValue<int64_t>("trigger-cps");
            if (gap <= limit) {
                s.fast++;
                s.interval = gap;
            } else {
                s.fast = 0;
            }

            // se activa al tercer toque rapido (o al segundo con quick-start)
            auto player = isPlayer1 ? m_player1 : m_player2;
            if (!s.active && s.fast >= (flag("quick-start") ? 1 : 2) && allowed(player)) {
                s.active = true;
                s.output = true;
                s.nextToggle = m_gameState.m_levelTime
                    + number("hold-percent") / 100.0 / targetCps(player, s);
                GJBaseGameLayer::handleButton(true, button, isPlayer1);
                return;
            }
        }

        // activo: tus toques solo mantienen vivo el spam
        if (!s.active) GJBaseGameLayer::handleButton(down, button, isPlayer1);
    }

    void updateIndicator() {
        auto label = this->getChildByID("indicator"_spr);
        bool show = flag("indicator") && (g_sides[0].active || g_sides[1].active);
        if (!label) {
            if (!show) return;
            auto text = CCLabelBMFont::create("SPAM", "bigFont.fnt");
            text->setID("indicator"_spr);
            text->setScale(0.4f);
            text->setColor({ 80, 255, 120 });
            text->setAnchorPoint({ 0.f, 0.f });
            text->setPosition({ 8.f, 8.f });
            this->addChild(text, 1000);
            label = text;
        }
        label->setVisible(show);
    }

    void update(float dt) {
        GJBaseGameLayer::update(dt);
        updateIndicator();
    }

    // corre en cada paso de fisica, no una vez por frame
    void processCommands(float dt, bool isHalfTick, bool isLastTick) {
        for (int i = 0; i < 2; i++) {
            auto& s = g_sides[i];
            if (!s.active) continue;

            bool isPlayer1 = i == 0;
            auto player = isPlayer1 ? m_player1 : m_player2;
            double idle = now() - s.lastPress;
            double release = std::max(0.15, s.interval * 1.5);

            // dejaste de tocar, mantuviste presionado o cambio el modo
            if (idle > release || !allowed(player) || !Mod::get()->getSettingValue<bool>("enabled")) {
                s.active = false;
                s.fast = 0;
                if (s.output != s.held) GJBaseGameLayer::handleButton(s.held, 1, isPlayer1);
                continue;
            }

            double period = 1.0 / targetCps(player, s);
            double hold = number("hold-percent") / 100.0;
            double time = m_gameState.m_levelTime;
            if (time >= s.nextToggle) {
                s.output = !s.output;
                double phase = period * (s.output ? hold : 1.0 - hold);
                s.nextToggle += phase;
                if (s.nextToggle < time) s.nextToggle = time + phase;
                GJBaseGameLayer::handleButton(s.output, 1, isPlayer1);
            }
        }
        GJBaseGameLayer::processCommands(dt, isHalfTick, isLastTick);
    }
};

class $modify(SpamPlayLayer, PlayLayer) {
    void resetLevel() {
        g_sides[0] = Side{};
        g_sides[1] = Side{};
        PlayLayer::resetLevel();
    }
};

class $modify(SpamPauseLayer, PauseLayer) {
    void customSetup() {
        PauseLayer::customSetup();

        auto sprite = ButtonSprite::create("Spam");
        sprite->setScale(0.6f);
        auto button = CCMenuItemSpriteExtra::create(
            sprite, this, menu_selector(SpamPauseLayer::onSpamSettings)
        );
        button->setID("settings-button"_spr);

        auto menu = CCMenu::create();
        menu->setID("menu"_spr);
        menu->setPosition({ 35.f, CCDirector::get()->getWinSize().height / 2 });
        menu->addChild(button);
        this->addChild(menu, 10);
    }

    void onSpamSettings(CCObject*) {
        openSettingsPopup(Mod::get());
    }
};
