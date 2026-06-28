#include common_scripts\utility;
#include maps\mp\_utility;
#include maps\mp\zombies\_zm;
#include maps\mp\zombies\_zm_utility;
#include maps\mp\gametypes_zm\_hud_util;

#define SPAWN_POINT (1706, 3439, -293)

main()
{
    fn = getfunction("maps/mp/zombies/_zm", "player_out_of_playable_area_monitor");
    if (isdefined(fn))
    {
        printf("replace player_out_of_playable_area_monitor");
        replacefunc(fn, ::r2l_player_out_of_playable_area_monitor);
    }

    if (builtinmethodexists("spawn"))
    {
        printf("replace spawn");
        replacebuiltinmethod("spawn", ::r2l_spawn);
    }
}

init()
{
    if (tolower(getdvar("mapname")) != "zm_tomb")
    {
        cmdexec("disconnect");
    }
    onplayerconnect_callback(::welcome_prints);
    onplayerconnect_callback(::velocity_hud);

    level.initial_round_wait_func = ::forever;

    flag_wait("initial_blackscreen_passed");
    thread gauntlet_r2l_watcher();
    thread open_doors();
    thread timer();
}

forever()
{
    level endon("end_game");
    while (true)
    {
        wait 0.05;
    }
}

r2l_spawn(origin, angles, mode)
{
    if (isplayer(self))
    {
        self invokebuiltin("spawn", SPAWN_POINT, angles, mode);
    }
    else
    {
        self invokebuiltin("spawn", origin, angles, mode);
    }
}

welcome_prints()
{
    level endon("end_game");
    self endon("disconnect");

    if (flag("start_zombie_round_logic"))
    {
        self waittill("spawned_player");
    }
    else
    {
        flag_wait("start_zombie_round_logic");
    }

    while (true)
    {
        wait 0.75;
        self iprintln("B2^1R2L PRACTICE ^7V^12");
        wait 0.75;
        self iprintln("Source: ^1github.com/B2ORG/T6-R2L");

        wait 300;
    }
}

velocity_hud()
{
    self.gauntlet_velocity_hud = self createfontstring("default", 1.1);
    self.gauntlet_velocity_hud setpoint("CENTER", "CENTER", 0, 200);
    self.gauntlet_velocity_hud.alpha = 0.75;

    while (true)
    {
        v = int(length(self getvelocity() * (1, 1, self isonground() ? 1 : 0)));
        self.gauntlet_velocity_hud.alpha = 0.75;
        self.gauntlet_velocity_hud velocity_scale(v, self);
        self.gauntlet_velocity_hud setvalue(v);

        wait 0.05;
    }
}

gauntlet_r2l_watcher()
{
    level endon("end_game");
    players = get_players();
    wait_time = get_player_out_of_playable_area_monitor_wait_time() * 1000;

    while (true)
    {
        foreach (player in players)
        {
            if (!isdefined(player._b2_last_deathbarrier_tick))
            {
                continue;
            }

            if (!player should_show_r2l_bar() && is_true(player._showing_r2l_bar))
            {
                player._r2l_hud destroyelem();
                player._showing_r2l_bar = false;

                if (player get_current_zone() == "zone_bunker_tank_b")
                {
                    iprintln("^2SUCCESS!");
                    wait 1;
                    cmdexec("fast_restart");
                }
            }
            else if (player should_show_r2l_bar() && !is_true(player._showing_r2l_bar))
            {
                player._r2l_hud = player createbar((1, 1, 1), 24, 2);
                player._r2l_hud setpoint("center", "center", 0, 12);
                player._showing_r2l_bar = true;
            }

            if (is_true(player._showing_r2l_bar))
            {
                diff = (gettime() - player._b2_last_deathbarrier_tick) / wait_time;
                if (isdefined(player._r2l_hud))
                {
                    player._r2l_hud updatebar(diff);
                    player._r2l_hud.color = is_true(player._failing_r2l) ? (1, 0, 0) : (0, 0, 0);
                }
            }
        }

        wait 0.05;
    }
}

should_show_r2l_bar()
{
    zone = self get_current_zone();
    if (!isdefined(zone))
    {
        return false;
    }
    switch (self get_current_zone())
    {
        case "zone_bunker_6":
            return true;
        case "zone_bunker_tank_b":
            return !self in_life_brush() && (self in_kill_brush() || !self in_enabled_playable_area());
    }
    return false;
}

r2l_player_out_of_playable_area_monitor()
{
    self notify("stop_player_out_of_playable_area_monitor");
    self endon("stop_player_out_of_playable_area_monitor");
    self endon("disconnect");
    level endon("end_game");

    while (!isdefined(self.characterindex))
    {
        wait 0.05;
    }

    wait(0.15 * self.characterindex);

    while (true)
    {
        self._b2_last_deathbarrier_tick = gettime();
        self._failing_r2l = false;
        if (!flag_exists("initial_blackscreen_passed") || !flag("initial_blackscreen_passed"))
        {
            wait get_player_out_of_playable_area_monitor_wait_time();
            continue;
        }

        if (self.sessionstate == "spectator")
        {
            wait get_player_out_of_playable_area_monitor_wait_time();
            continue;
        }

        if (is_true(level.hostmigration_occured))
        {
            wait get_player_out_of_playable_area_monitor_wait_time();
            continue;
        }

        if (!self in_life_brush() && (self in_kill_brush() || !self in_enabled_playable_area()))
        {
            if (!isdefined(level.player_out_of_playable_area_monitor_callback) || self [[level.player_out_of_playable_area_monitor_callback]]())
            {
                self._failing_r2l = true;
                self playlocalsound(level.zmb_laugh_alias);
                wait 0.5;

                self setorigin(SPAWN_POINT);
                iprintln("^1FAIL!");
            }
        }

        wait get_player_out_of_playable_area_monitor_wait_time();
    }
}

velocity_scale(vel, player)
{
    self.color = (0.6, 0, 0);
    self.glowcolor = (0.3, 0, 0);

    if (player hasperk("specialty_longersprint"))
    {
        vel -= 40;
    }

    if (vel < 330)
    {
        self.color = (0.6, 1, 0.6);
        self.glowcolor = (0.4, 0.7, 0.4);
    }
    else if (vel <= 340)
    {
        self.color = (0.8, 1, 0.6);
        self.glowcolor = (0.6, 0.7, 0.4);
    }
    else if (vel <= 350)
    {
        self.color = (1, 1, 0.6);
        self.glowcolor = (0.7, 0.7, 0.4);
    }
    else if (vel <= 360)
    {
        self.color = (1, 0.8, 0.4);
        self.glowcolor = (0.7, 0.6, 0.2);
    }
    else if (vel <= 370)
    {
        self.color = (1, 0.6, 0.2);
        self.glowcolor = (0.7, 0.4, 0.1);
    }
    else if (vel <= 380)
    {
        self.color = (1, 0.2, 0);
        self.glowcolor = (0.7, 0.1, 0);
    }
}

open_doors()
{
    zombie_doors = getentarray("zombie_door", "targetname");
    foreach (door in zombie_doors)
    {
        door notify("trigger", gethostplayer(), true);
        wait 0.05;
    }
}

timer()
{
    level endon("end_game");
    timer_hud = createserverfontstring("default" , 1.6);
    timer_hud setpoint("LEFT", "TOPRIGHT", 0, 0);
    timer_hud.alpha = 1;
    timer_hud.color = (1, 1, 1);

    wait 0.05;
    timer_hud settenthstimerup(0.05);
}
