// Does concurrent res_ninit/res_nmkquery/res_ndestroy with per-thread state
// corrupt the heap on macOS? (QDnsLookup does this from its thread pool.)
// usage: resolv-threads <threads> <iterations> [init-global]
#include <arpa/nameser.h>
#include <pthread.h>
#include <resolv.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int iterations;

static void *worker(void *arg)
{
    (void)arg;
    for (int i = 0; i < iterations; ++i) {
        struct __res_state state;
        memset(&state, 0, sizeof(state));
        if (res_ninit(&state) < 0) {
            continue;
        }
        unsigned char buffer[512];
        res_nmkquery(&state, ns_o_query, "_xmpp-client._tcp.example.com", ns_c_in, ns_t_srv,
                     NULL, 0, NULL, buffer, sizeof(buffer));
        res_ndestroy(&state);
    }
    return NULL;
}

int main(int argc, char **argv)
{
    int threads = argc > 1 ? atoi(argv[1]) : 8;
    iterations = argc > 2 ? atoi(argv[2]) : 20000;
    if (argc > 3) {
        res_init();
    }
    pthread_t t[64];
    for (int i = 0; i < threads; ++i) {
        pthread_create(&t[i], NULL, worker, NULL);
    }
    for (int i = 0; i < threads; ++i) {
        pthread_join(t[i], NULL);
    }
    printf("ok\n");
    return 0;
}
