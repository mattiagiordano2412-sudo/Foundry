#import <UIKit/UIKit.h>
#include "three_ui_state.h"
/* Deliberately separate from USMDuoLobby. No production call site until the
 * actual 3-player guest/transport/original-event bridge is verified. */
#define USM3_UI_INVITE_CAP 384u
typedef enum { USM3_CONFIG_HOST=0,USM3_CONFIG_JOIN=1 } USM3UIRole;
typedef enum { USM3_ACTION_READY=1,USM3_ACTION_NOT_READY=2,USM3_ACTION_START=3,USM3_ACTION_LEAVE=4 } USM3UIAction;
typedef struct {
    bool (*runtimeAvailable)(void);
    bool (*takeExplicitRequest)(uint64_t *token,USM3UIRole *role);
    bool (*configure)(uint64_t token,USM3UIRole role,const char *name,const char *invite);
    void (*cancelRequest)(uint64_t token);
    bool (*readAuthenticatedHostSnapshot)(USM3UISnapshot *out);
    /* Must revalidate session + sequence, host authority and readiness.
       Return accepted intent, not completed action. Leave is local and safe even stale. */
    bool (*submit)(uint64_t session,uint32_t hostSeq,USM3UIAction action);
    /* Separate backend-validated private invite for guest slot 1 or 2. */
    bool (*copyInvite)(uint64_t session,unsigned guestSlot,char out[USM3_UI_INVITE_CAP]);
} USM3UIBridge;
void USMThreeLobbyPump(UIViewController *presenter,const USM3UIBridge *bridge);
UIView *USMThreeEventHUDCreate(void);
void USMThreeEventHUDUpdate(UIView *hud,const USM3UIViewState *state);
