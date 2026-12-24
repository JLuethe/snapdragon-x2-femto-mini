// Expand each 128-value PTQ1_0 block into two Q2_0 blocks, preserving its FP16 scale.
#include "ggml.h"
#include "gguf.h"
#include "llama.h"
#include <cstdio>
#include <cstring>
#include <vector>
#include <filesystem>

int main(int argc, char **argv) {
    if (argc != 3 || std::filesystem::exists(argv[2])) return 2;
    ggml_context *data = nullptr;
    auto *src = gguf_init_from_file(argv[1], {false, &data});
    if (!src || !data) return 1;
    auto *dst = gguf_init_empty();
    gguf_set_kv(dst, src);
    gguf_set_val_u32(dst, "general.file_type", LLAMA_FTYPE_MOSTLY_Q2_0);
    gguf_set_val_str(dst, "x2.layout", "Ternary experts in Q2_0, original Q3_K attention and output");
    std::vector<std::vector<unsigned char>> buffers;
    const auto from = ggml_get_type_traits(GGML_TYPE_PTQ1_0)->to_float;
    const auto to = ggml_get_type_traits(GGML_TYPE_Q2_0)->to_float;
    if (!from || !to || ggml_type_size(GGML_TYPE_PTQ1_0)!=28 || ggml_type_size(GGML_TYPE_Q2_0)!=18) return 1;
    for (int64_t i=0; i<gguf_get_n_tensors(src); ++i) {
        auto *t = ggml_get_tensor(data, gguf_get_tensor_name(src,i));
        if (!t || !t->data) return 1;
        gguf_add_tensor(dst,t);
        if (t->type != GGML_TYPE_PTQ1_0) continue;
        if (t->ne[0]%128 || !strstr(t->name,"_exps.weight")) return 1;
        const int64_t blocks = ggml_nelements(t)/128;
        auto *buf = buffers.emplace_back(blocks*36).data();
        int bad=0;
        #pragma omp parallel for reduction(|:bad)
        for (int64_t b=0;b<blocks;++b) {
            const auto *p=static_cast<const unsigned char *>(t->data)+28*b;
            auto *q=buf+36*b;
            memcpy(q,p+26,2);
            memcpy(q+18,p+26,2);
            float original[128], check[128];
            from(p,original,128);
            for (int j=0;j<128;++j) {
                const int code = (original[j]>0) - (original[j]<0) + 1;
                q[(j/64)*18+2+(j%64)/4] |= code << (2*(j%4));
            }
            to(q,check,128);
            for (int j=0;j<128;++j) bad |= original[j]!=check[j];
        }
        if (bad) { std::fprintf(stderr,"Mismatch in %s\n",t->name); return 1; }
        gguf_set_tensor_type(dst,t->name,GGML_TYPE_Q2_0);
        gguf_set_tensor_data(dst,t->name,buf);
        std::fprintf(stderr,"%s: %lld exact weights\n",t->name,(long long)ggml_nelements(t));
    }
    if (buffers.size()!=48) return 1;
    bool ok=gguf_write_to_file(dst,argv[2],false);
    gguf_free(dst);
    gguf_free(src);
    ggml_free(data);
    return ok ? 0 : 1;
}
