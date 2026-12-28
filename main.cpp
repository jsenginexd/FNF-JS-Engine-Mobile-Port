#include <Geode/Geode.hpp>
#include <Geode/modify/GJBaseGameLayer.hpp>
#include <Geode/modify/PlayLayer.hpp>
#include <Geode/modify/PauseLayer.hpp>
#include <Geode/ui/GeodeUI.hpp>
#include <algorithm>
#include <chrono>
#include <cmath>
#include <string>

using namespace geode::prelude;

namespace {
    enum GameMode { Cube, Ship, Ball, Ufo, Wave, Robot, Spider, Swing, ModeCount };
    char const* const g_names[ModeCount] = {
        "cube", "ship", "ball", "ufo", "wave", "robot", "spider", "swing"
    };

    // ajustes leidos una vez por frame, no en cada paso de fisica
    struct Config {
        bool enabled = true, indicator = true, straight = true;
        bool quickStart = false, matchSpeed = false;
        double triggerCps = 8, hold = 0.5, cpsOther = 10;
        double cps[ModeCount] = {};
        bool help[ModeCount] = {};
    };

    struct Side {
        double lastPress = -10.0;
        double interval = 0.1;    // separacion entre tus ultimos toques
        double nextToggle = 0.0;  // en tiempo del nivel
        double startY = 0.0;      // altura a mantener
        double lastY = 0.0, lastTime = 0.0, speed = 0.0;
        double accel = 1200.0;    // inercia medida del modo
        double bounce = 0.0;      // cuanto sube cada toque del ufo
        double clickY = 0.0, peakY = 0.0;
        int samples = 0;
        GameMode mode = Cube;
        int fast = 0;
        bool held = false;        // tu dedo
        bool active = false;
        bool output = false;      // boton que ve el juego
    };

    // margen para que el redondeo del reloj no haga perder un paso de fisica
    constexpr double SLACK = 0.001;

    Config g_config;
    Side g_sides[2];

    void loadConfig() {
        auto mod = Mod::get();
        auto flag = [&](std::string const& k) { return mod->getSettingValue<bool>(k); };
        auto num = [&](std::string const& k) {
            return static_cast<double>(mod->getSettingValue<int64_t>(k));
        };
        g_config.enabled = flag("enabled");
        g_config.indicator = flag("indicator");
        g_config.straight = flag("go-straight");
        g_config.quickStart = flag("quick-start");
        g_config.matchSpeed = flag("match-speed");
        g_config.triggerCps = num("trigger-cps");
        g_config.hold = num("hold-percent") / 100.0;
        g_config.cpsOther = num("max-other");
        for (int m = 0; m < ModeCount; m++) {
            bool flying = m == Ship || m == Wave || m == Ufo || m == Swing;
            g_config.cps[m] = flying ? num(std::string("limit-") + g_names[m]) : g_config.cpsOther;
            g_config.help[m] = flag(std::string("mode-") + g_names[m]);
        }
    }

    double now() {
        using namespace std::chrono;
        return duration<double>(steady_clock::now().time_since_epoch()).count();
    }

    GameMode modeOf(PlayerObject* p) {
        if (p->m_isShip) return Ship;
        if (p->m_isDart) return Wave;
        if (p->m_isBird) return Ufo;
        if (p->m_isSwing) return Swing;
        if (p->m_isBall) return Ball;
        if (p->m_isRobot) return Robot;
        if (p->m_isSpider) return Spider;
        return Cube;
    }

    bool allowed(PlayerObject* p) {
        return p && g_config.enabled && g_config.help[modeOf(p)];
    }

    double targetCps(GameMode mode, Side const& s) {
        if (g_config.matchSpeed) {
            return std::clamp(1.0 / std::max(s.interval, 0.001), 2.0, 60.0);
        }
        return std::max(g_config.cps[mode], 1.0);
    }

    // decide si el boton debe estar presionado para mantener la altura
    bool wantPress(PlayerObject* p, GameMode mode, Side& s, double time) {
        double y = p->getPositionY();
        // portal de teletransporte: la altura nueva pasa a ser la meta
        if (std::abs(y - s.startY) > 150.0) s.startY = y;

        bool flipped = p->m_isUpsideDown;
        // donde quedaria si frena ahora: inercia real + un paso de margen
        double stop = s.speed * std::abs(s.speed) / (2.0 * s.accel) + s.speed * 0.01;
        double ahead = mode == Ship || mode == Swing ? stop : s.speed / 240.0;
        double error = s.startY - (y + ahead);  // positivo: hay que subir

        if (mode == Swing) {
            // cada toque invierte la gravedad
            bool wantFlipped = error > 0;
            return !s.output && flipped != wantFlipped && time + SLACK >= s.nextToggle;
        }

        bool away = flipped ? error < 0 : error > 0;  // ir contra la gravedad
        if (mode == Ufo) {
            // toca medio rebote debajo de la meta para quedar centrado
            double sign = flipped ? -1.0 : 1.0;
            bool falling = s.speed * sign <= 0;
            double threshold = s.startY - sign * s.bounce * 0.5;
            return !s.output && falling && (y + s.speed / 240.0 - threshold) * sign <= 0;
        }
        return away;  // ship y wave
    }
}

class $modify(SpamLayer, GJBaseGameLayer) {
    void handleButton(bool down, int button, bool isPlayer1) {
        // 1 = saltar. Izquierda y derecha no se tocan.
        if (button != 1) {
            GJBaseGameLayer::handleButton(down, button, isPlayer1);
            return;
        }

        int index = isPlayer1 ? 0 : 1;
        auto& s = g_sides[index];
        auto player = isPlayer1 ? m_player1 : m_player2;
        s.held = down;

        if (down && g_config.enabled) {
            double t = now();
            double gap = t - s.lastPress;
            s.lastPress = t;
            if (gap <= 1.0 / g_config.triggerCps) {
                s.fast++;
                s.interval = gap;
            } else {
                s.fast = 0;
                if (player) s.startY = player->getPositionY();
            }

            if (!s.active && s.fast >= (g_config.quickStart ? 1 : 2) && allowed(player)) {
                double time = m_gameState.m_levelTime;
                s.active = true;
                s.output = true;
                s.speed = 0.0;
                s.samples = 0;
                s.accel = 1200.0;
                s.bounce = 0.0;
                s.mode = modeOf(player);
                s.clickY = s.peakY = player->getPositionY();
                s.lastY = player->getPositionY();
                s.lastTime = time;
                s.nextToggle = time + 0.5 / targetCps(modeOf(player), s);
                GJBaseGameLayer::handleButton(true, button, isPlayer1);
                return;
            }
        }

        // activo: tus toques solo mantienen vivo el spam
        if (!s.active) GJBaseGameLayer::handleButton(down, button, isPlayer1);
    }

    void updateIndicator() {
        auto label = this->getChildByID("indicator"_spr);
        bool show = g_config.indicator && (g_sides[0].active || g_sides[1].active);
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
        if (!show) return;
        // modo y distancia a la altura que intenta mantener
        int i = g_sides[0].active ? 0 : 1;
        auto player = i == 0 ? m_player1 : m_player2;
        if (!player) return;
        auto text = std::string("SPAM ") + g_names[modeOf(player)];
        if (g_config.straight) {
            int off = static_cast<int>(std::lround(player->getPositionY() - g_sides[i].startY));
            text += (off > 0 ? " +" : " ") + std::to_string(off);
        }
        static_cast<CCLabelBMFont*>(label)->setString(text.c_str());
    }

    void update(float dt) {
        loadConfig();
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
            double release = std::max(0.15, s.interval * 1.5);

            // dejaste de tocar, mantuviste presionado o cambio el modo
            if (now() - s.lastPress > release || !allowed(player)) {
                s.active = false;
                s.fast = 0;
                if (s.output != s.held) GJBaseGameLayer::handleButton(s.held, 1, isPlayer1);
                continue;
            }

            auto mode = modeOf(player);
            double time = m_gameState.m_levelTime;
            double y = player->getPositionY();
            // cambio de modo: la inercia anterior ya no sirve
            if (mode != s.mode) {
                s.mode = mode;
                s.accel = 1200.0;
                s.bounce = 0.0;
                s.samples = 0;
                s.clickY = s.peakY = y;
            }
            if (time > s.lastTime) {
                double step = time - s.lastTime;
                double speed = (y - s.lastY) / step;
                double accel = std::abs(speed - s.speed) / step;
                // se ignoran saltos raros (portales, orbes, choques)
                if (s.samples > 1 && accel > 100.0 && accel < 8000.0) {
                    s.accel += 0.1 * (accel - s.accel);
                }
                s.samples++;
                s.speed = speed;
                s.lastY = y;
                s.lastTime = time;
            }
            double sign = player->m_isUpsideDown ? -1.0 : 1.0;
            if ((y - s.peakY) * sign > 0) s.peakY = y;

            double period = 1.0 / targetCps(mode, s);
            bool flying = mode == Ship || mode == Wave || mode == Ufo || mode == Swing;
            bool press = s.output;

            if (g_config.straight && flying) {
                bool wanted = wantPress(player, mode, s, time);
                if (mode == Ufo || mode == Swing) {
                    // toques cortos: se suelta enseguida
                    if (s.output) press = time + SLACK < s.nextToggle - period * 0.5;
                    else press = wanted && time + SLACK >= s.nextToggle;
                    if (press && !s.output) {
                        s.nextToggle = time + period;
                        double rise = (s.peakY - s.clickY) * sign;
                        if (rise > 0.0 && rise < 120.0) s.bounce = rise;
                        s.clickY = s.peakY = y;
                    }
                } else if (time + SLACK >= s.nextToggle && wanted != s.output) {
                    press = wanted;
                    s.nextToggle = time + period * 0.5;  // limite de CPS
                }
            } else if (time + SLACK >= s.nextToggle) {
                press = !s.output;
                double phase = period * (press ? g_config.hold : 1.0 - g_config.hold);
                s.nextToggle += phase;
                if (s.nextToggle < time) s.nextToggle = time + phase;
            }

            if (press != s.output) {
                s.output = press;
                GJBaseGameLayer::handleButton(press, 1, isPlayer1);
            }
        }
        GJBaseGameLayer::processCommands(dt, isHalfTick, isLastTick);
    }
};

class $modify(SpamPlayLayer, PlayLayer) {
    void resetLevel() {
        loadConfig();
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
